// File: lib/features/emotion_scan/application/emotion_scan_controller.dart
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import '../../../../core/constants.dart';
import '../../../../core/logger.dart';
import '../../../../core/utils/ema_smoother.dart';
import '../domain/emotion.dart';
import '../domain/emotion_prediction.dart';
import '../infrastructure/camera/camera_service.dart';
import '../infrastructure/camera/camera_frame.dart';
import '../infrastructure/vision/face_detector_service.dart';
import '../infrastructure/ml/emotion_model_service.dart';
import '../infrastructure/processing/frame_processor.dart';
import 'emotion_scan_state.dart';

/// Central [ChangeNotifier] that owns the entire pipeline.
///
/// The screen creates one instance, calls [initialize()], then reacts to
/// [notifyListeners()] to rebuild the UI.
class EmotionScanController extends ChangeNotifier {
  EmotionScanController() : _log = const AppLogger('EmotionScanController') {
    _smoother = EmaSmoother(
      alpha:  AppConstants.defaultEmaAlpha,
      length: AppConstants.numClasses,
    );
    _processor = FrameProcessor(
      faceDetector: _faceDetector,
      modelService: _modelService,
      smoother:     _smoother,
    );
  }

  final AppLogger _log;

  // ── Services ──────────────────────────────────────────────────────────────
  final CameraService       _cameraService = CameraService();
  final FaceDetectorService _faceDetector  = FaceDetectorService();
  final EmotionModelService _modelService  = EmotionModelService();
  late  EmaSmoother         _smoother;
  late  FrameProcessor      _processor;

  // ── State ─────────────────────────────────────────────────────────────────
  EmotionScanState _state = const EmotionScanState();
  EmotionScanState get state => _state;

  /// Expose controller for the CameraPreview widget.
  CameraController? get cameraController => _cameraService.controller;

  // ── FPS measurement ──────────────────────────────────────────────────────
  int      _inferCount    = 0;
  DateTime _fpsWindowStart = DateTime.now();

  // ── Emotion hold-time anti-flicker ────────────────────────────────────────
  Emotion? _displayedEmotion;
  DateTime _lastEmotionSwitch = DateTime.now();

  // ── Lifecycle ─────────────────────────────────────────────────────────────

  Future<void> initialize() async {
    _log.d('initialize()');

    final modelResult = await _modelService.load();
    if (modelResult.isErr) {
      _emit(_state.copyWith(errorMessage: modelResult.errMessage));
      return;
    }
    _emit(_state.copyWith(isModelReady: true));

    final camResult = await _cameraService.initialise();
    if (camResult.isErr) {
      _emit(_state.copyWith(errorMessage: camResult.errMessage));
      return;
    }
    _emit(_state.copyWith(isCameraReady: true, clearError: true));
  }

  Future<void> start() async {
    if (!_state.isReady || _state.isRunning) return;

    final result = await _cameraService.startStream(_onFrame);
    if (result.isErr) {
      _emit(_state.copyWith(errorMessage: result.errMessage));
      return;
    }
    _emit(_state.copyWith(isRunning: true));
    _log.d('Pipeline started');
  }

  Future<void> stop() async {
    await _cameraService.stopStream();
    _emit(_state.copyWith(isRunning: false, clearFace: true));
    _log.d('Pipeline stopped');
  }

  void toggleDebugPanel() =>
      _emit(_state.copyWith(showDebugPanel: !_state.showDebugPanel));

  void toggleSmoothing() {
    final enabled = !_state.isSmoothingEnabled;
    if (!enabled) _smoother.reset();
    _emit(_state.copyWith(isSmoothingEnabled: enabled));
  }

  void setSmoothingAlpha(double alpha) {
    _smoother.alpha = alpha;
    _emit(_state.copyWith(smoothingAlpha: alpha));
  }

  // ── Camera stream callback ────────────────────────────────────────────────

  /// Called on the camera plugin thread for every incoming frame (~30 fps).
  /// We hand it off asynchronously; heavy work stays off the UI thread.
  void _onFrame(CameraFrame frame) {
    _processFrameAsync(frame);
  }

  Future<void> _processFrameAsync(CameraFrame frame) async {
    final result =
        await _processor.process(frame, _state.isSmoothingEnabled);

    // Throttled / busy — just record the flag.
    if (result.wasThrottled) {
      if (!_state.isThrottling) _emit(_state.copyWith(isThrottling: true));
      return;
    }

    _updateFps();
    _applyResult(result);
  }

  void _applyResult(FrameProcessorResult result) {
    if (result.probabilities.isEmpty) {
      // No face or inference error.
      _emit(_state.copyWith(
        faceResult:       result.faceResult,
        faceDetectionMs:  result.faceDetectionMs,
        classificationMs: result.classificationMs,
        isThrottling:     false,
        clearFace:        result.faceResult == null,
      ));
      return;
    }

    final labels = _modelService.labels;
    if (labels.isEmpty) return;

    // Find the top-probability class.
    final probs  = result.probabilities;
    int topIdx   = 0;
    for (int i = 1; i < probs.length; i++) {
      if (probs[i] > probs[topIdx]) topIdx = i;
    }

    final topEmotion = _labelToEmotion(labels[topIdx]);
    final confidence = probs[topIdx];

    // ── Emotion hold-time ─────────────────────────────────────────────────
    // Prevent the label from switching unless the new emotion has been
    // dominant for at least [AppConstants.emotionHoldMs] ms.
    final now      = DateTime.now();
    final holdMs   = now.difference(_lastEmotionSwitch).inMilliseconds;
    final canSwitch = holdMs >= AppConstants.emotionHoldMs;

    if (_displayedEmotion == null) {
      _displayedEmotion = topEmotion;
    } else if (topEmotion != _displayedEmotion && canSwitch) {
      _displayedEmotion   = topEmotion;
      _lastEmotionSwitch  = now;
    }

    final prediction = EmotionPrediction(
      emotion:       _displayedEmotion!,
      confidence:    confidence,
      probabilities: probs,
      labels:        labels,
    );

    _emit(_state.copyWith(
      prediction:       prediction,
      faceResult:       result.faceResult,
      faceDetectionMs:  result.faceDetectionMs,
      classificationMs: result.classificationMs,
      isThrottling:     false,
    ));
  }

  void _updateFps() {
    _inferCount++;
    final now     = DateTime.now();
    final elapsed = now.difference(_fpsWindowStart).inMilliseconds;
    if (elapsed >= 1000) {
      final fps    = _inferCount * 1000.0 / elapsed;
      _inferCount  = 0;
      _fpsWindowStart = now;
      _emit(_state.copyWith(inferenceFps: fps));
    }
  }

  Emotion _labelToEmotion(String label) => switch (label.toLowerCase().trim()) {
    'happy'                     => Emotion.happy,
    'sad'                       => Emotion.sad,
    'angry'                     => Emotion.angry,
    'surprised' || 'surprise'   => Emotion.surprised,
    _                           => Emotion.neutral,
  };

  void _emit(EmotionScanState next) {
    _state = next;
    notifyListeners();
  }

  // ── Dispose ───────────────────────────────────────────────────────────────

  @override
  void dispose() {
    _doDispose(); // schedule async cleanup without awaiting
    super.dispose();
  }

  Future<void> _doDispose() async {
    await _cameraService.dispose();
    await _faceDetector.dispose();
    _modelService.dispose();
    _log.d('EmotionScanController fully disposed');
  }
}
