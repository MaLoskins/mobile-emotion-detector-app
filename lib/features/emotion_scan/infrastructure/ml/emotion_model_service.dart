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
/// tflite_flutter version notes
/// ─────────────────────────────
/// We target tflite_flutter ^0.12.0.
///
/// The .reshape() extension that existed in 0.10.x was unreliable across
/// Dart SDK upgrades (and is what caused the UnmodifiableUint8ListView
/// crash in 0.10.4). We instead build the nested-list input tensor
/// explicitly and keep the output as a flat List<double>.
/// This works identically in 0.10.x and 0.12.x.
///
/// Input buffer note
/// ─────────────────
/// We pre-allocate _inputBuffer (Float32List) and copy into it before
/// each inference to avoid repeated GC pressure. The nested input List
/// required by interpreter.run() is rebuilt per call (unavoidable with
/// tflite_flutter's current API), but the Float32List source is reused.
class EmotionModelService {
  EmotionModelService() : _log = const AppLogger('EmotionModelService');

  final AppLogger _log;
  Interpreter?    _interpreter;
  List<String>    _labels = [];

  late final Float32List _inputBuffer; // length = flatInputLength, reused each call

  bool         get isReady => _interpreter != null && _labels.isNotEmpty;
  List<String> get labels  => List.unmodifiable(_labels);

  // ── Load ────────────────────────────────────────────────────────────────

  Future<Result<void>> load() async {
    try {
      // ── Labels ────────────────────────────────────────────────────────
      final labelsRaw =
          await rootBundle.loadString(AppConstants.labelsAssetPath);
      _labels = labelsRaw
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

      _log.d('Model input  shape: '
          '${_interpreter!.getInputTensor(0).shape}');
      _log.d('Model output shape: '
          '${_interpreter!.getOutputTensor(0).shape}');

      // ── Pre-allocate reusable input buffer ────────────────────────────
      _inputBuffer = Float32List(ModelConfig.flatInputLength);

      return const Ok(null);
    } catch (e, st) {
      _log.e('load() failed', e, st);
      return Err('Failed to load emotion model: $e', e, st);
    }
  }

  // ── Inference ───────────────────────────────────────────────────────────

  /// Run inference on [inputData], a flat Float32List of length
  /// [ModelConfig.flatInputLength] representing [1 × H × W × C] RGB pixels
  /// normalised to [0.0, 1.0].
  ///
  /// Returns a List<double> probability vector of length [numClasses].
  Result<List<double>> classify(Float32List inputData) {
    if (_interpreter == null) return const Err('Model not loaded');

    try {
      // Copy new pixel data into the pre-allocated buffer.
      _inputBuffer.setAll(0, inputData);

      // ── Build nested input tensor ───────────────────────────────────
      // tflite_flutter's run() expects a nested List<dynamic> that mirrors
      // the tensor shape [1, H, W, C]. We construct it from _inputBuffer.
      //
      // We do NOT use .reshape() — it changed between tflite_flutter
      // versions and was the root cause of the build failure in 0.10.4.
      final int S = ModelConfig.inputSize;
      final int C = ModelConfig.inputChannels;

      // Build [H][W][C] slice first, then wrap in the batch dimension.
      final List<List<List<double>>> hwc = List.generate(
        S,
        (r) => List.generate(
          S,
          (c) => List.generate(
            C,
            (ch) => _inputBuffer[r * S * C + c * C + ch],
          ),
        ),
      );
      final input = [hwc]; // shape: [1, H, W, C]

      // ── Build output buffer ─────────────────────────────────────────
      // A simple List<double> wrapped in the batch dimension [1, N].
      final outputList = List<double>.filled(ModelConfig.numClasses, 0.0);
      final output     = [outputList]; // shape: [1, N]

      _interpreter!.run(input, output);

      // outputList is mutated in-place by run().
      List<double> probs = outputList;

      // If the model outputs raw logits (no softmax layer), convert now.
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
