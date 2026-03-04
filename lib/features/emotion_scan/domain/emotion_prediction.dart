// File: lib/features/emotion_scan/domain/emotion_prediction.dart
import 'emotion.dart';

/// The full output of one inference + smoothing cycle.
class EmotionPrediction {
  const EmotionPrediction({
    required this.emotion,
    required this.confidence,
    required this.probabilities,
    required this.labels,
  });

  final Emotion       emotion;
  final double        confidence;   // smoothed probability of the top emotion
  final List<double>  probabilities; // full smoothed distribution
  final List<String>  labels;        // label for each probability index

  static const EmotionPrediction empty = EmotionPrediction(
    emotion:       Emotion.neutral,
    confidence:    0,
    probabilities: [],
    labels:        [],
  );
}
