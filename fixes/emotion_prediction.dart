// File: lib/features/emotion_scan/domain/emotion_prediction.dart
import 'emotion.dart';

class EmotionPrediction {
  const EmotionPrediction({
    required this.emotion,
    required this.confidence,
    required this.probabilities,
    required this.labels,
  });

  final Emotion       emotion;
  final double        confidence;
  final List<double>  probabilities;
  final List<String>  labels;

  static const EmotionPrediction empty = EmotionPrediction(
    emotion:       Emotion.happy,
    confidence:    0,
    probabilities: [],
    labels:        [],
  );
}
