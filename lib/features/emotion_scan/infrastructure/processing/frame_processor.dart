// File: lib/features/emotion_scan/infrastructure/processing/frame_processor.dart
//
// Orchestrates the per-frame pipeline: face detection → coordinate
// transform → YUV-to-RGB conversion → face crop → TFLite inference →
// EMA smoothing.
//
// Two coordinate spaces are in play:
//   Display space — ML Kit's output; portrait-oriented, used by the painter.
//   Raw sensor space — unrotated landscape buffer; used by FaceCropper.
//
// The bounding box from ML Kit (display space) is converted to raw sensor
// coordinates via toRawSensorCoords() before cropping so the correct
// image region is fed to the model.

import 'dart:typed_data';
import '../../../../core/logger.dart';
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

class FrameProcessorResult {
  const FrameProcessorResult({
    required this.faceResult,
    required this.probabilities,
    required this.faceDetectionMs,
    required this.classificationMs,
    required this.wasThrottled,
  });

  /// The face result in DISPLAY coordinate space — used by the overlay painter.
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

    // Copy raw bytes synchronously before any await so native ImageReader
    // buffers are freed immediately (prevents "Image buffer dropped by GC").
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

    // displayFace: bounding box in ML Kit's output (rotated display) space.
    // Passed to the overlay painter which handles the rotation transform itself.
    final FaceDetectionResult? displayFace = fdResult.unwrap;

    if (displayFace == null) {
      _smoother.reset();
      return FrameProcessorResult(
        faceResult:       null,
        probabilities:    const [],
        faceDetectionMs:  faceMs,
        classificationMs: 0,
        wasThrottled:     false,
      );
    }

    // ── Stage 2: Convert display-space box → raw sensor-space box ────────
    //
    // displayFace is kept for the overlay painter (rotation-aware).
    // rawFace is derived for FaceCropper which indexes the unrotated buffer.
    final FaceDetectionResult rawFace = FaceDetectionResult(
      boundingBox:       displayFace.toRawSensorCoords(),
      imageWidth:        displayFace.imageWidth,
      imageHeight:       displayFace.imageHeight,
      sensorOrientation: displayFace.sensorOrientation,
      isFrontCamera:     displayFace.isFrontCamera,
    );

    _log.d('display box: ${displayFace.boundingBox} '
            '→ raw box: ${rawFace.boundingBox}');

    // ── Stage 3: Image conversion ────────────────────────────────────────
    final clsTimer = Timing();
    late Uint8List rgbBytes;
    try {
      rgbBytes = ImageConverter.toRgbFromBytes(frameBytes);
    } catch (e) {
      _log.w('Image conversion failed: $e');
      return FrameProcessorResult(
        faceResult:       displayFace,
        probabilities:    const [],
        faceDetectionMs:  faceMs,
        classificationMs: 0,
        wasThrottled:     false,
      );
    }

    // ── Stage 4: Crop using RAW coords, resize, normalise ─────────────────
    final Float32List tensor = FaceCropper.cropAndResize(
      rgbBytes,
      frameBytes.width,   // raw width  = 720
      frameBytes.height,  // raw height = 480
      rawFace,            // box in raw sensor coordinates
    );

    // ── Stage 5: TFLite inference ────────────────────────────────────────
    final inferResult = _modelService.classify(tensor);
    final clsMs       = clsTimer.stop();

    if (inferResult.isErr) {
      _log.w('Inference failed: ${inferResult.errMessage}');
      return FrameProcessorResult(
        faceResult:       displayFace,
        probabilities:    const [],
        faceDetectionMs:  faceMs,
        classificationMs: clsMs,
        wasThrottled:     false,
      );
    }

    final List<double> rawProbs = inferResult.unwrap;
    _log.d('raw probs: ${rawProbs.map((p) => p.toStringAsFixed(2)).join(', ')}');

    // ── Stage 6: EMA smoothing ────────────────────────────────────────────
    final List<double> smoothed = smoothingEnabled
        ? _smoother.update(rawProbs)
        : List<double>.unmodifiable(rawProbs);

    return FrameProcessorResult(
      faceResult:       displayFace, // painter uses display-space box
      probabilities:    smoothed,
      faceDetectionMs:  faceMs,
      classificationMs: clsMs,
      wasThrottled:     false,
    );
  }
}
