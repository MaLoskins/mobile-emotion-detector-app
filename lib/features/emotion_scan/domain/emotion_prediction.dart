// File: lib/features/emotion_scan/domain/emotion_prediction.dart

/// Model-agnostic prediction result.
///
/// Labels and class count are driven entirely by `labels.txt` at runtime.
/// No hardcoded emotion enum — swap models freely without code changes.
class EmotionPrediction {
  const EmotionPrediction({
    required this.topLabel,
    required this.topIndex,
    required this.confidence,
    required this.probabilities,
    required this.labels,
  });

  /// Display name of the highest-probability class.
  final String topLabel;

  /// Index of the highest-probability class in [probabilities]/[labels].
  final int topIndex;

  /// Probability of the top class (0.0 – 1.0).
  final double confidence;

  /// Full probability vector (length == labels.length).
  final List<double> probabilities;

  /// Class names loaded from labels.txt.
  final List<String> labels;
}
