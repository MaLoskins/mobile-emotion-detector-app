// File: lib/features/emotion_scan/infrastructure/processing/frame_processor.dart
import 'dart:typed_data';
import '../../../../core/logger.dart';
import '../../../../core/result.dart';
import '../../../../core/utils/ema_smoother.dart';
import '../../../../core/utils/rate_limiter.dart';
import '../../../../core/utils/stopwatch_utils.dart';
import '../../../../core/constants.dart';
import '../camera/camera_frame.dart';
import '../vision/face_detector_service.dart';
import '../vision/face_detection_result.dart';
import '../ml/emotion_model_service.dart';
import 'image_converter.dart';
import 'face_cropper.dart';

/// Result bundle from a single frame processing cycle.
class FrameProcessorResult {
  const FrameProcessorResult({
    required this.faceResult,
    required this.probabilities,
    required this.faceDetectionMs,
    required this.classificationMs,
    required this.wasThrottled,
  });

  final FaceDetectionResult? faceResult;
  final List<double>         probabilities; // smoothed, length = numClasses
  final double               faceDetectionMs;
  final double               classificationMs;
  final bool                 wasThrottled;

  static const FrameProcessorResult throttled = FrameProcessorResult(
    faceResult:       null,
    probabilities:    [],
    faceDetectionMs:  0,
    classificationMs: 0,
    wasThrottled:     true,
  );
}

/// Orchestrates the full frame → face detection → crop → inference pipeline.
///
/// Concurrency contract
/// ────────────────────
/// The [_busy] flag prevents a new frame from entering the pipeline while
/// a previous one is still in-flight across `await` suspension points.
/// Excess frames are dropped immediately — we always want the *latest*
/// result, never a stale backlog.
class FrameProcessor {
  FrameProcessor({
    required FaceDetectorService  faceDetector,
    required EmotionModelService  modelService,
    required EmaSmoother          smoother,
  })  : _faceDetector = faceDetector,
        _modelService  = modelService,
        _smoother      = smoother,
        _rateLimiter   = RateLimiter(maxPerSecond: AppConstants.maxInferenceFps),
        _log           = const AppLogger('FrameProcessor');

  final FaceDetectorService _faceDetector;
  final EmotionModelService _modelService;
  final EmaSmoother         _smoother;
  final RateLimiter         _rateLimiter;
  final AppLogger           _log;

  bool _busy = false;

  // ── Public ────────────────────────────────────────────────────────────────

  Future<FrameProcessorResult> process(
      CameraFrame frame, bool smoothingEnabled) async {
    if (!_rateLimiter.tryAcquire() || _busy) {
      return FrameProcessorResult.throttled;
    }
    _busy = true;
    try {
      return await _runPipeline(frame, smoothingEnabled);
    } finally {
      _busy = false;
    }
  }

  // ── Pipeline ─────────────────────────────────────────────────────────────

  Future<FrameProcessorResult> _runPipeline(
      CameraFrame frame, bool smoothingEnabled) async {

    // ── Stage 1: Face detection ──────────────────────────────────────────
    final fdTimer  = Timing();
    final fdResult = await _faceDetector.detect(frame);
    final faceMs   = fdTimer.stop();

    if (fdResult.isErr) {
      _log.w('Face detection failed: ${fdResult.errMessage}');
      return FrameProcessorResult(
        faceResult:       null,
        probabilities:    const [],
        faceDetectionMs:  faceMs,
        classificationMs: 0,
        wasThrottled:     false,
      );
    }

    // FIX: use .unwrap instead of explicit (fdResult as Ok<...>).value cast.
    // The `unwrap` getter is now defined directly on the sealed class, so
    // the type is always inferred correctly (no more List<dynamic> leakage).
    final FaceDetectionResult? face = fdResult.unwrap;

    if (face == null) {
      _smoother.reset();
      return FrameProcessorResult(
        faceResult:       null,
        probabilities:    const [],
        faceDetectionMs:  faceMs,
        classificationMs: 0,
        wasThrottled:     false,
      );
    }

    // ── Stage 2: Image conversion ────────────────────────────────────────
    late Uint8List rgbBytes;
    try {
      rgbBytes = ImageConverter.toRgb(frame.image);
    } catch (e) {
      _log.w('Image conversion failed: $e');
      return FrameProcessorResult(
        faceResult:       face,
        probabilities:    const [],
        faceDetectionMs:  faceMs,
        classificationMs: 0,
        wasThrottled:     false,
      );
    }

    // ── Stage 3: Crop + resize + normalise ──────────────────────────────
    final clsTimer = Timing();
    final Float32List tensor = FaceCropper.cropAndResize(
      rgbBytes,
      frame.image.width,
      frame.image.height,
      face,
    );

    // ── Stage 4: TFLite inference ────────────────────────────────────────
    final inferResult = _modelService.classify(tensor);
    final clsMs       = clsTimer.stop();

    if (inferResult.isErr) {
      _log.w('Inference failed: ${inferResult.errMessage}');
      return FrameProcessorResult(
        faceResult:       face,
        probabilities:    const [],
        faceDetectionMs:  faceMs,
        classificationMs: clsMs,
        wasThrottled:     false,
      );
    }

    // FIX: .unwrap is now typed correctly as List<double> — no more
    // List<dynamic> assignment error.
    final List<double> rawProbs = inferResult.unwrap;

    // ── Stage 5: EMA smoothing ────────────────────────────────────────────
    // _smoother.update() returns List<double> (unmodifiable).
    // rawProbs is already List<double>, so no cast or wrapper needed.
    final List<double> smoothed = smoothingEnabled
        ? _smoother.update(rawProbs)
        : List<double>.unmodifiable(rawProbs);

    return FrameProcessorResult(
      faceResult:       face,
      probabilities:    smoothed,
      faceDetectionMs:  faceMs,
      classificationMs: clsMs,
      wasThrottled:     false,
    );
  }
}
