// File: lib/features/emotion_scan/infrastructure/ml/model_config.dart
import '../../../../core/constants.dart';

/// Documents the expected TFLite model interface.
///
/// All dimensions are derived from [AppConstants] so there is a single
/// source of truth. Update constants.dart when swapping models.
///
/// If the replacement model outputs post-softmax probabilities, set
/// [outputIsProbability] = true to skip the in-code softmax step.
class ModelConfig {
  const ModelConfig._();

  static const int  inputSize           = AppConstants.modelInputSize;
  static const int  numClasses          = AppConstants.numClasses;
  static const int  inputChannels       = AppConstants.inputChannels;
  static const bool outputIsProbability = false;

  /// Flat input buffer length: 1 x H x W x C.
  static const int flatInputLength =
      1 * inputSize * inputSize * inputChannels;

  /// Flat output buffer length: 1 x N.
  static const int flatOutputLength = 1 * numClasses;
}
