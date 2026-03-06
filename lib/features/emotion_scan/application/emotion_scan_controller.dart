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

  final CameraService       _cameraService = CameraService();
  final FaceDetectorService _faceDetector  = FaceDetectorService();
  final EmotionModelService _modelService  = EmotionModelService();
  late  EmaSmoother         _smoother;
  late  FrameProcessor      _processor;

  EmotionScanState _state = const EmotionScanState();
  EmotionScanState get state => _state;

  CameraController? get cameraController => _cameraService.controller;

  int      _inferCount     = 0;
  DateTime _fpsWindowStart = DateTime.now();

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

  void toggleDebugPanel()  => _emit(_state.copyWith(showDebugPanel: !_state.showDebugPanel));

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

  void _onFrame(CameraFrame frame) => _processFrameAsync(frame);

  Future<void> _processFrameAsync(CameraFrame frame) async {
    final result = await _processor.process(frame, _state.isSmoothingEnabled);

    if (result.wasThrottled) {
      if (!_state.isThrottling) _emit(_state.copyWith(isThrottling: true));
      return;
    }

    _updateFps();
    _applyResult(result);
  }

  void _applyResult(FrameProcessorResult result) {
    if (result.probabilities.isEmpty) {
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

    final probs = result.probabilities;
    int topIdx  = 0;
    for (int i = 1; i < probs.length; i++) {
      if (probs[i] > probs[topIdx]) topIdx = i;
    }

    final topEmotion = _labelToEmotion(labels[topIdx]);
    final confidence = probs[topIdx];

    final now     = DateTime.now();
    final canSwitch =
        now.difference(_lastEmotionSwitch).inMilliseconds >= AppConstants.emotionHoldMs;

    if (_displayedEmotion == null) {
      _displayedEmotion = topEmotion;
    } else if (topEmotion != _displayedEmotion && canSwitch) {
      _displayedEmotion  = topEmotion;
      _lastEmotionSwitch = now;
    }

    _emit(_state.copyWith(
      prediction: EmotionPrediction(
        emotion:       _displayedEmotion!,
        confidence:    confidence,
        probabilities: probs,
        labels:        labels,
      ),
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
      final fps   = _inferCount * 1000.0 / elapsed;
      _inferCount = 0;
      _fpsWindowStart = now;
      _emit(_state.copyWith(inferenceFps: fps));
    }
  }

  // ── Label → Emotion mapping ───────────────────────────────────────────────
  // Must match assets/models/labels.txt:
  //   0 = angry  1 = fear  2 = happy  3 = sad  4 = surprise
  Emotion _labelToEmotion(String label) => switch (label.toLowerCase().trim()) {
    'neutral'                    => Emotion.neutral,
    'happiness' || 'happy'       => Emotion.happy,
    'surprise' || 'surprised'    => Emotion.surprise,
    'sadness'  || 'sad'          => Emotion.sad,
    'anger'    || 'angry'        => Emotion.angry,
    'disgust'                    => Emotion.disgust,
    'fear'                       => Emotion.fear,
    'contempt'                   => Emotion.contempt,
    _                            => Emotion.neutral,
  };

  void _emit(EmotionScanState next) {
    _state = next;
    notifyListeners();
  }

  @override
  void dispose() {
    _doDispose();
    super.dispose();
  }

  Future<void> _doDispose() async {
    await _cameraService.dispose();
    await _faceDetector.dispose();
    _modelService.dispose();
    _log.d('EmotionScanController disposed');
  }
}
