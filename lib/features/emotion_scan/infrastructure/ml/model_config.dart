// File: lib/features/emotion_scan/infrastructure/ml/model_config.dart
import '../../../../core/constants.dart';

/// Documents the expected TFLite model interface.
///
/// ┌──────────────────────────────────────────────────────────────────┐
/// │  Input tensor :  [1, 224, 224, 3]  float32                       │
/// │                  RGB, row-major, pixels ÷ 255 → [0.0, 1.0]      │
/// │                                                                   │
/// │  Output tensor:  [1, 5]            float32                       │
/// │                  Post-softmax probability distribution            │
/// │                  Index → label (see assets/models/labels.txt):   │
/// │                    0 = happy                                      │
/// │                    1 = neutral                                    │
/// │                    2 = sad                                        │
/// │                    3 = surprised                                  │
/// │                    4 = angry                                      │
/// └──────────────────────────────────────────────────────────────────┘
///
/// If your model uses raw logits (no softmax layer), set
/// [outputIsProbability] = false and the inference service will apply
/// softmax before returning.
class ModelConfig {
  const ModelConfig._();

  static const int    inputSize          = AppConstants.modelInputSize; // 224
  static const int    numClasses         = AppConstants.numClasses;     // 5
  static const int    inputChannels      = AppConstants.inputChannels;  // 3
  static const bool   outputIsProbability = true;

  /// Flat input buffer length: 1 * H * W * C
  static const int flatInputLength =
      1 * inputSize * inputSize * inputChannels;

  /// Flat output buffer length: 1 * N
  static const int flatOutputLength = 1 * numClasses;
}
