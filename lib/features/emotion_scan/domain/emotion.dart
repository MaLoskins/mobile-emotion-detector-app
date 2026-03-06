// File: lib/features/emotion_scan/domain/emotion.dart
//
// Emotion classes for vicksam/fer-model (FER-Plus).
// Order matches assets/models/labels.txt:
//   0 = neutral, 1 = happiness, 2 = surprise, 3 = sadness,
//   4 = anger,   5 = disgust,   6 = fear,     7 = contempt

enum Emotion {
  neutral,
  happy,
  surprise,
  sad,
  angry,
  disgust,
  fear,
  contempt;

  String get displayName => switch (this) {
        Emotion.neutral  => 'Neutral 😐',
        Emotion.happy    => 'Happy 😄',
        Emotion.surprise => 'Surprised 😮',
        Emotion.sad      => 'Sad 😢',
        Emotion.angry    => 'Angry 😠',
        Emotion.disgust  => 'Disgusted 🤢',
        Emotion.fear     => 'Fear 😨',
        Emotion.contempt => 'Contempt 😒',
      };
}