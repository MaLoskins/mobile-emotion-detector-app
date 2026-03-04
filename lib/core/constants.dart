// File: lib/core/constants.dart
//
// All tuneable pipeline knobs live here. Change ONE place to update
// the entire codebase.

class AppConstants {
  AppConstants._();

  // ── Asset paths ────────────────────────────────────────────────────────
  static const String modelAssetPath  = 'assets/models/emotion.tflite';
  static const String labelsAssetPath = 'assets/models/labels.txt';

  // ── Model I/O ─────────────────────────────────────────────────────────
  //
  // Assumption: model expects float32 input tensor  [1, 224, 224, 3]
  //             pixels normalised to [0.0, 1.0] (divide raw uint8 by 255).
  //             model output tensor [1, numClasses] — post-softmax probs.
  //
  // To change input size or channel count, update these two constants;
  // the rest of the pipeline reads them.
  static const int   modelInputSize = 224;
  static const int   inputChannels  = 3;   // RGB
  static const int   numClasses     = 5;   // must match labels.txt line count

  // ── Pipeline throttle ─────────────────────────────────────────────────
  /// Maximum inferences per second fed into the ML pipeline.
  static const int maxInferenceFps = 12;

  // ── EMA smoothing defaults ────────────────────────────────────────────
  /// alpha ∈ (0, 1]. 1 = no smoothing; lower = smoother / more latency.
  static const double defaultEmaAlpha = 0.30;

  /// Minimum time (ms) before the displayed emotion label may change.
  /// Prevents rapid "flicker" on borderline confidence scores.
  static const int emotionHoldMs = 400;
}
