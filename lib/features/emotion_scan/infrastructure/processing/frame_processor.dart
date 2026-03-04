// File: lib/features/emotion_scan/infrastructure/processing/frame_processor.dart
//
// KEY FIX in this revision
// ────────────────────────
// The "Image buffer dropped by GC" logcat warning occurs because a
// CameraImage is backed by native Android ImageReader buffers. Once a frame
// arrives in the stream callback, Android's ImageReader holds it open until
// the Dart GC finalises the CameraImage wrapper — which can be 100s of ms
// later. Meanwhile the ImageReader pool fills up and drops new frames.
//
// Fix: extract every byte array we need from the CameraImage IMMEDIATELY
// at the START of the pipeline (before any awaits). We copy the raw bytes
// into plain Dart Uint8Lists, which lets the native buffer be reclaimed as
// soon as the CameraImage goes out of scope — without waiting for GC.
//
// This is exactly what the "copy early, release early" pattern means in
// camera streaming contexts.

import 'dart:typed_data';
import '../../../../core/logger.dart';
import '../../../../core/result.dart';
import '../../../../core/utils/ema_smoother.dart';
import '../../../../core/utils/rate_limiter.dart';
import '../../../../core/utils/stopwatch_utils.dart';
import '../../../../core/constants.dart';
import '../camera/camera_frame.dart';
import '../camera/camera_frame_bytes.dart';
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
  final List<double>         probabilities;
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

  Future<FrameProcessorResult> _runPipeline(
      CameraFrame frame, bool smoothingEnabled) async {

    // ── CRITICAL: copy all bytes out of the CameraImage BEFORE any await ──
    //
    // CameraImage.planes[i].bytes are views into native ImageReader buffers.
    // If we pass the CameraFrame across an await boundary, the Dart GC has
    // no way to know the native buffer is still needed, and Android may
    // reclaim it (causing the "Image buffer dropped" logcat message and
    // potential data corruption).
    //
    // By copying into plain Dart Uint8Lists here (synchronously, before any
    // await), the native buffer can be freed as soon as this scope exits.
    final CameraFrameBytes frameBytes = CameraFrameBytes.copyFrom(frame);

    // ── Stage 1: Face detection ──────────────────────────────────────────
    final fdTimer  = Timing();
    final fdResult = await _faceDetector.detectFromBytes(frameBytes);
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

    // ── Stage 2: Image conversion (bytes already copied — safe) ──────────
    final clsTimer = Timing();
    late Uint8List rgbBytes;
    try {
      rgbBytes = ImageConverter.toRgbFromBytes(frameBytes);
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
    final Float32List tensor = FaceCropper.cropAndResize(
      rgbBytes,
      frameBytes.width,
      frameBytes.height,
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

    final List<double> rawProbs = inferResult.unwrap;

    // ── Stage 5: EMA smoothing ────────────────────────────────────────────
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
