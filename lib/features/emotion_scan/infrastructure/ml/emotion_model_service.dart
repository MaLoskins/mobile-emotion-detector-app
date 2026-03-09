// File: lib/features/emotion_scan/infrastructure/ml/emotion_model_service.dart
//
// Loads a TFLite model and its labels, and runs inference via the low-level
// tensor API (setTo / invoke / tensor.data). This path writes directly to
// the tensor's native memory without shape inference or resizing:
//
//   1. allocateTensors() at load time — locks tensor shapes from the model.
//   2. tensor.setTo(Float32List) — copies raw bytes into the input tensor.
//   3. interpreter.invoke() — executes the graph in-place.
//   4. tensor.data — reads raw output bytes from the output tensor.

import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:tflite_flutter/tflite_flutter.dart';
import '../../../../core/constants.dart';
import '../../../../core/logger.dart';
import '../../../../core/result.dart';
import '../../../../core/utils/math_utils.dart';
import 'model_config.dart';

class EmotionModelService {
  EmotionModelService() : _log = const AppLogger('EmotionModelService');

  final AppLogger  _log;
  Interpreter?     _interpreter;
  List<String>     _labels = [];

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
        _log.w('Label count (${_labels.length}) != numClasses '
            '(${ModelConfig.numClasses}). '
            'Update AppConstants.numClasses to match labels.txt.');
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

      return const Ok(null);
    } catch (e, st) {
      _log.e('load() failed', e, st);
      return Err('Failed to load emotion model: $e', e, st);
    }
  }

  // ── Inference ───────────────────────────────────────────────────────────

  /// [inputData] — flat Float32List of length H x W x C (see ModelConfig).
  ///
  /// Layout: row-major [H, W, C] (without batch dimension).
  /// Values normalised to [0.0, 1.0].
  ///
  /// Returns a probability vector of length [ModelConfig.numClasses].
  Result<List<double>> classify(Float32List inputData) {
    final interp = _interpreter;
    if (interp == null) return const Err('Model not loaded');

    try {
      interp.getInputTensor(0).setTo(inputData);
      interp.invoke();

      final ByteData outputBytes =
          interp.getOutputTensor(0).data.buffer.asByteData();
      const int n = ModelConfig.numClasses;
      final List<double> probs = List.generate(
        n,
        (i) => outputBytes.getFloat32(i * 4, Endian.little),
      );

      _log.d('raw output: ${probs.map((p) => p.toStringAsFixed(4)).join(', ')}');

      final List<double> result =
          ModelConfig.outputIsProbability ? probs : MathUtils.softmax(probs);

      return Ok(result);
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
