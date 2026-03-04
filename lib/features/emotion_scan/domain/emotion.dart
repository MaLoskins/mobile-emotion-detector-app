// File: lib/features/emotion_scan/domain/emotion.dart

/// The set of emotions the model can recognise.
/// Keep this in sync with assets/models/labels.txt (same order).
enum Emotion {
  happy,
  neutral,
  sad,
  surprised,
  angry;

  String get displayName => switch (this) {
        Emotion.happy     => 'Happy 😄',
        Emotion.neutral   => 'Neutral 😐',
        Emotion.sad       => 'Sad 😢',
        Emotion.surprised => 'Surprised 😮',
        Emotion.angry     => 'Angry 😠',
      };
}
