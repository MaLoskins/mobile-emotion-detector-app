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
  // Model: Dafisns/human-emotion-recognition (MIT licence)
  //   https://huggingface.co/Dafisns/human-emotion-recognition
  //
  // Input tensor:  [1, 128, 128, 1]  float32
  //                GRAYSCALE — single luminance channel, NOT RGB.
  //                Pixels normalised to [0.0, 1.0] (divide uint8 by 255).
  //
  // Output tensor: [1, 8]  float32  (post-softmax probabilities)
  //                Index → label (must match assets/models/labels.txt):
  //                  0 = neutral
  //                  1 = happiness
  //                  2 = surprise
  //                  3 = sadness
  //                  4 = anger
  //                  5 = disgust
  //                  6 = fear
  //                  7 = contempt
  //
  // To switch to a different model, update these four constants; the rest
  // of the pipeline reads them automatically.
static const int modelInputSize = 48;  // was 128   // height == width
  static const int inputChannels  = 1;     // 1 = grayscale, 3 = RGB
  static const int numClasses     = 8;     // must match labels.txt line count

  // ── Pipeline throttle ─────────────────────────────────────────────────
  /// Maximum inferences per second fed into the ML pipeline.
  static const int maxInferenceFps = 12;

  // ── EMA smoothing defaults ────────────────────────────────────────────
  /// alpha ∈ (0, 1]. 1 = no smoothing; lower = smoother / more latency.
  static const double defaultEmaAlpha = 0.30;

  /// Minimum time (ms) before the displayed emotion label may change.
  static const int emotionHoldMs = 400;
}
