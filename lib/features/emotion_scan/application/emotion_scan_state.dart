// File: lib/features/emotion_scan/application/emotion_scan_state.dart
import 'package:flutter/foundation.dart';
import '../domain/emotion_prediction.dart';
import '../infrastructure/vision/face_detection_result.dart';

/// Immutable snapshot of everything the UI needs.
@immutable
class EmotionScanState {
  const EmotionScanState({
    this.isRunning       = false,
    this.isModelReady    = false,
    this.isCameraReady   = false,
    this.prediction,
    this.faceResult,
    this.errorMessage,
    this.inferenceFps    = 0,
    this.faceDetectionMs = 0,
    this.classificationMs = 0,
    this.isThrottling    = false,
    this.isSmoothingEnabled = true,
    this.smoothingAlpha  = 0.30,
    this.showDebugPanel  = false,
  });

  final bool isRunning;
  final bool isModelReady;
  final bool isCameraReady;
  final EmotionPrediction? prediction;
  final FaceDetectionResult? faceResult;
  final String? errorMessage;
  final double inferenceFps;
  final double faceDetectionMs;
  final double classificationMs;
  final bool isThrottling;
  final bool isSmoothingEnabled;
  final double smoothingAlpha;
  final bool showDebugPanel;

  bool get isReady => isModelReady && isCameraReady;

  EmotionScanState copyWith({
    bool? isRunning,
    bool? isModelReady,
    bool? isCameraReady,
    EmotionPrediction? prediction,
    FaceDetectionResult? faceResult,
    String? errorMessage,
    double? inferenceFps,
    double? faceDetectionMs,
    double? classificationMs,
    bool? isThrottling,
    bool? isSmoothingEnabled,
    double? smoothingAlpha,
    bool? showDebugPanel,
    // Explicit clear flags so callers can null-out optional fields.
    bool clearError = false,
    bool clearFace  = false,
  }) => EmotionScanState(
    isRunning:        isRunning        ?? this.isRunning,
    isModelReady:     isModelReady     ?? this.isModelReady,
    isCameraReady:    isCameraReady    ?? this.isCameraReady,
    prediction:       prediction       ?? this.prediction,
    faceResult:       clearFace  ? null : (faceResult   ?? this.faceResult),
    errorMessage:     clearError ? null : (errorMessage ?? this.errorMessage),
    inferenceFps:     inferenceFps     ?? this.inferenceFps,
    faceDetectionMs:  faceDetectionMs  ?? this.faceDetectionMs,
    classificationMs: classificationMs ?? this.classificationMs,
    isThrottling:     isThrottling     ?? this.isThrottling,
    isSmoothingEnabled: isSmoothingEnabled ?? this.isSmoothingEnabled,
    smoothingAlpha:   smoothingAlpha   ?? this.smoothingAlpha,
    showDebugPanel:   showDebugPanel   ?? this.showDebugPanel,
  );
}
