// File: lib/features/emotion_scan/domain/emotion.dart
//
// Emotion classes for Dafisns/human-emotion-recognition model.
// Order (and display names) match assets/models/labels.txt:
//   0 = angry, 1 = fear, 2 = happy, 3 = sad, 4 = surprise

enum Emotion {
  angry,
  fear,
  happy,
  sad,
  surprise;

  String get displayName => switch (this) {
        Emotion.angry    => 'Angry 😠',
        Emotion.fear     => 'Fear 😨',
        Emotion.happy    => 'Happy 😄',
        Emotion.sad      => 'Sad 😢',
        Emotion.surprise => 'Surprised 😮',
      };
}
