// File: lib/core/constants.dart
//
// All tuneable pipeline knobs live here. Change ONE place to update
// the entire codebase.
//
// To switch models, update the four Model I/O constants below and replace
// the .tflite + labels.txt assets. The rest of the pipeline (cropper,
// inference service, UI) reads these values automatically.

class AppConstants {
  AppConstants._();

  // ── Asset paths ────────────────────────────────────────────────────────
  static const String modelAssetPath  = 'assets/models/emotion.tflite';
  static const String labelsAssetPath = 'assets/models/labels.txt';

  // ── Model I/O ─────────────────────────────────────────────────────────
  //
  // Current model: vicksam/fer-model (FER-Plus, MIT licence)
  //
  // Input tensor :  [1, 48, 48, 1]  float32  — grayscale, pixels / 255.
  // Output tensor:  [1, 8]          float32  — raw logits (softmax applied
  //                 in code). Class labels are loaded from labels.txt at
  //                 runtime; the pipeline is model-agnostic.
  //
  static const int modelInputSize = 48;   // height == width
  static const int inputChannels  = 1;    // 1 = grayscale, 3 = RGB
  static const int numClasses     = 8;    // must match labels.txt line count

  // ── Pipeline throttle ─────────────────────────────────────────────────
  /// Maximum inferences per second fed into the ML pipeline.
  static const int maxInferenceFps = 12;

  // ── EMA smoothing defaults ────────────────────────────────────────────
  /// alpha in (0, 1]. 1 = no smoothing; lower = smoother / more latency.
  static const double defaultEmaAlpha = 0.30;

  /// Minimum time (ms) before the displayed label may change.
  static const int emotionHoldMs = 400;
}
