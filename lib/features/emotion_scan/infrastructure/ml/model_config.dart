// File: lib/features/emotion_scan/infrastructure/ml/model_config.dart
import '../../../../core/constants.dart';

/// Documents the expected TFLite model interface.
///
/// ┌──────────────────────────────────────────────────────────────────────┐
/// │  Model : Dafisns/human-emotion-recognition (MIT licence)              │
/// │  URL   : https://huggingface.co/Dafisns/human-emotion-recognition    │
/// │                                                                       │
/// │  Input tensor :  [1, 128, 128, 1]  float32                           │
/// │                  GRAYSCALE, row-major.                                │
/// │                  Pixels ÷ 255 → [0.0, 1.0].                          │
/// │                                                                       │
/// │  Output tensor:  [1, 5]            float32                           │
/// │                  Post-softmax probability distribution.               │
/// │                  Index → label (must match labels.txt):              │
/// │                    0 = angry                                          │
/// │                    1 = fear                                           │
/// │                    2 = happy                                          │
/// │                    3 = sad                                            │
/// │                    4 = surprise                                       │
/// └──────────────────────────────────────────────────────────────────────┘
///
/// If your replacement model outputs raw logits (no softmax layer), set
/// [outputIsProbability] = false — the inference service will apply softmax.
class ModelConfig {
  const ModelConfig._();

  static const int  inputSize           = AppConstants.modelInputSize; // 128
  static const int  numClasses          = AppConstants.numClasses;     // 5
  static const int  inputChannels       = AppConstants.inputChannels;  // 1
  static const bool outputIsProbability = false;

  /// Flat input buffer length: 1 × H × W × C
  static const int flatInputLength =
      1 * inputSize * inputSize * inputChannels;

  /// Flat output buffer length: 1 × N
  static const int flatOutputLength = 1 * numClasses;
}
