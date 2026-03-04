// File: lib/features/emotion_scan/infrastructure/ml/emotion_model_service.dart
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:tflite_flutter/tflite_flutter.dart';
import '../../../../core/constants.dart';
import '../../../../core/logger.dart';
import '../../../../core/result.dart';
import '../../../../core/utils/math_utils.dart';
import 'model_config.dart';

/// Loads the TFLite emotion model once and runs inference.
///
/// Input tensor shape : [1, 128, 128, 1]  — grayscale float32
/// Output tensor shape: [1, 5]            — probability distribution
///
/// We build the nested input List that tflite_flutter's run() requires
/// without using .reshape() (which is version-unstable).
///
/// For a grayscale model the innermost List has length 1 (not 3),
/// matching [1, H, W, 1] rather than [1, H, W, 3].
class EmotionModelService {
  EmotionModelService() : _log = const AppLogger('EmotionModelService');

  final AppLogger _log;
  Interpreter?    _interpreter;
  List<String>    _labels = [];

  late final Float32List _inputBuffer; // reused each call, length = flatInputLength

  bool         get isReady => _interpreter != null && _labels.isNotEmpty;
  List<String> get labels  => List.unmodifiable(_labels);

  // ── Load ────────────────────────────────────────────────────────────────

  Future<Result<void>> load() async {
    try {
      // ── Labels ────────────────────────────────────────────────────────
      final raw = await rootBundle.loadString(AppConstants.labelsAssetPath);
      _labels   = raw
          .split('\n')
          .map((l) => l.trim())
          .where((l) => l.isNotEmpty)
          .toList();

      if (_labels.length != ModelConfig.numClasses) {
        _log.w('Label count (${_labels.length}) ≠ numClasses '
            '(${ModelConfig.numClasses}). Update AppConstants.numClasses.');
      }
      _log.d('Labels loaded: $_labels');

      // ── TFLite Interpreter ────────────────────────────────────────────
      _interpreter = await Interpreter.fromAsset(
        AppConstants.modelAssetPath,
        options: InterpreterOptions()..threads = 2,
      );
      _interpreter!.allocateTensors();

      _log.d('Model input  shape: ${_interpreter!.getInputTensor(0).shape}');
      _log.d('Model output shape: ${_interpreter!.getOutputTensor(0).shape}');

      _inputBuffer = Float32List(ModelConfig.flatInputLength);

      return const Ok(null);
    } catch (e, st) {
      _log.e('load() failed', e, st);
      return Err('Failed to load emotion model: $e', e, st);
    }
  }

  // ── Inference ───────────────────────────────────────────────────────────

  /// [inputData] — flat Float32List of length [ModelConfig.flatInputLength].
  ///
  /// For this model: 128 × 128 × 1 = 16 384 floats, grayscale [0.0, 1.0].
  Result<List<double>> classify(Float32List inputData) {
    if (_interpreter == null) return const Err('Model not loaded');

    try {
      _inputBuffer.setAll(0, inputData);

      // Build nested input tensor: shape [1, H, W, C].
      // For grayscale (C=1) the innermost list has exactly 1 element.
      final int S = ModelConfig.inputSize;    // 128
      final int C = ModelConfig.inputChannels; // 1

      final List<List<List<List<double>>>> hwc = List.generate(
        1,   // batch dimension
        (_) => List.generate(
          S, // height
          (r) => List.generate(
            S, // width
            (c) => List.generate(
              C, // channels (1 for grayscale)
              (ch) => _inputBuffer[r * S * C + c * C + ch],
            ),
          ),
        ),
      );

      // Output: shape [1, numClasses]
      final outputList = List<double>.filled(ModelConfig.numClasses, 0.0);
      final output     = [outputList];

      _interpreter!.run(hwc, output);

      List<double> probs = outputList;
      if (!ModelConfig.outputIsProbability) {
        probs = MathUtils.softmax(probs);
      }

      return Ok(probs);
    } catch (e, st) {
      _log.e('classify() failed', e, st);
      return Err('Inference error: $e', e, st);
    }
  }

  void dispose() {
    _interpreter?.close();
    _interpreter = null;
    _log.d('EmotionModelService disposed');
  }
}
