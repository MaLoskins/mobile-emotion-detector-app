// File: lib/features/emotion_scan/infrastructure/processing/frame_processor.dart
//
// KEY FIX in this revision
// ────────────────────────
// ML Kit returns face bounding boxes in the ROTATED (display-upright)
// coordinate space — NOT in the raw sensor frame space. For this device
// (sensorOrientation=270°, raw frame 720×480 landscape):
//
//   ML Kit output space : portrait 480×720  (x∈[0,480), y∈[0,720))
//   Raw frame space     : landscape 720×480 (x∈[0,720), y∈[0,480))
//
// Before this fix, FaceCropper received display coordinates and used them
// directly to index into the raw RGB buffer, extracting the completely wrong
// region (background / partial frame instead of the face). The model then
// received garbage pixels, produced near-zero logits for all classes, and
// EMA smoothing drove all probabilities toward 0% within 1–2 seconds.
//
// Fix: call face.toRawSensorCoords() immediately after detection to convert
// the bounding box back to raw sensor pixel coordinates BEFORE passing it
// to FaceCropper. The FaceBoxPainter still receives the original display-
// space result (its own coordinate transform handles the rotation).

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
    // CRITICAL: FaceCropper indexes into the raw YUV→RGB buffer which is
    // in the unrotated sensor frame coordinate space. ML Kit returns the
    // bounding box in the rotated display space. We must invert the rotation
    // before cropping or we extract the wrong region entirely.
    //
    // We keep [displayFace] for the overlay painter (which has its own
    // rotation-aware transform) and derive [rawFace] for the cropper.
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
      rawFace,            // box in raw sensor coordinates ← THE FIX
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
