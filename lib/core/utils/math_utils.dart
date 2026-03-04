// File: lib/core/utils/math_utils.dart
import 'dart:math' as math;

class MathUtils {
  MathUtils._();

  /// Numerically-stable softmax over a flat double list.
  static List<double> softmax(List<double> logits) {
    final maxVal = logits.reduce(math.max);
    final exps   = logits.map((v) => math.exp(v - maxVal)).toList();
    final sum    = exps.reduce((a, b) => a + b);
    return exps.map((e) => e / sum).toList();
  }

  static double clamp(double v, double lo, double hi) =>
      v < lo ? lo : (v > hi ? hi : v);
}
