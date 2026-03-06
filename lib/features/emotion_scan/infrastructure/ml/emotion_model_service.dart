// File: lib/features/emotion_scan/infrastructure/ml/emotion_model_service.dart
//
// INFERENCE APPROACH — third attempt, now using tensor.setTo / invoke / tensor.data
// ─────────────────────────────────────────────────────────────────────────────────
//
// History of what failed and why:
//
// Attempt 1 — interpreter.run(nestedList, [outputList])
//   Problem: tflite_flutter 0.12.x accepts the call but never writes the
//   output buffer. All probabilities stay at 0.0. Silent failure.
//
// Attempt 2 — interpreter.runForMultipleInputs([Float32List], {0: Float32List})
//   Problem: tflite_flutter infers the input tensor shape from the provided
//   object. A Float32List of length 16384 is treated as shape [16384] (1D),
//   NOT [1,128,128,1] (4D). The runtime then calls resizeInputTensor + 
//   allocateTensors internally, which fails with:
//     "input->dims->size != 4 (1 != 4)"
//     "Node number 0 (CONV_2D) failed to prepare"
//
// Attempt 3 — tensor.setTo / interpreter.invoke / tensor.data   ← this file
//   setTo() copies raw bytes into the tensor's native memory directly,
//   with NO shape inference and NO resize. allocateTensors() was already
//   called at load time with the correct shape [1,128,128,1]. invoke()
//   runs the graph in-place. getOutputTensor(0).data returns the raw output
//   bytes as a ByteData, which we read as float32 values.
//   This is the lowest-level, most reliable path across all tflite_flutter
//   versions.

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
        _log.w('Label count (${_labels.length}) ≠ numClasses '
            '(${ModelConfig.numClasses}). '
            'Update AppConstants.numClasses to match labels.txt.');
      }
      _log.d('Labels loaded: $_labels');

      // ── TFLite Interpreter ────────────────────────────────────────────
      _interpreter = await Interpreter.fromAsset(
        AppConstants.modelAssetPath,
        options: InterpreterOptions()..threads = 2,
      );

      // allocateTensors() sets the input tensor shape to [1,128,128,1] as
      // defined by the model. We must NOT call it again during inference
      // (that is what the previous approach triggered, causing the 1D→4D
      // shape mismatch error).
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

  /// [inputData] — flat Float32List, length = H × W × C = 128 × 128 × 1 = 16384.
  ///
  /// Layout: row-major [H, W, C] (without batch dimension):
  ///   index = row * (W * C) + col * C + channel
  ///   For C=1 (grayscale): index = row * W + col, value ∈ [0.0, 1.0]
  ///
  /// Returns a List<double> probability vector of length [numClasses] (5).
  Result<List<double>> classify(Float32List inputData) {
    final interp = _interpreter;
    if (interp == null) return const Err('Model not loaded');

    try {
      // ── Step 1: copy input bytes into the input tensor directly ────────
      //
      // tensor.setTo(Float32List) writes the raw float bytes into the
      // tensor's native memory with no shape inference and no resize.
      // The tensor was already shaped [1,128,128,1] by allocateTensors().
      interp.getInputTensor(0).setTo(inputData);

      // ── Step 2: run the graph ─────────────────────────────────────────
      //
      // invoke() executes the graph in-place using the tensor buffers that
      // were set up by allocateTensors(). It does not resize any tensors.
      interp.invoke();

      // ── Step 3: read output bytes ─────────────────────────────────────
      //
      // getOutputTensor(0).data returns a ByteData view over the output
      // tensor's native memory. We read numClasses float32 values from it.
      final ByteData outputBytes = interp.getOutputTensor(0).data.buffer.asByteData();
      final int      n           = ModelConfig.numClasses;
      final List<double> probs   = List.generate(
        n,
        (i) => outputBytes.getFloat32(i * 4, Endian.little),
      );

      _log.d('raw output: ${probs.map((p) => p.toStringAsFixed(4)).join(', ')}');

      // Apply softmax if the model outputs raw logits (no softmax layer).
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