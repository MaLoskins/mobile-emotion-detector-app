// File: lib/features/emotion_scan/presentation/widgets/emotion_hud.dart
import 'package:flutter/material.dart';
import '../../domain/emotion.dart';
import '../../domain/emotion_prediction.dart';

class EmotionHud extends StatelessWidget {
  const EmotionHud({
    super.key,
    this.prediction,
    required this.hasFace,
  });

  final EmotionPrediction? prediction;
  final bool               hasFace;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding:    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color:        Colors.black.withOpacity(0.65),
        borderRadius: BorderRadius.circular(14),
        border:       Border.all(color: Colors.white12),
      ),
      child: hasFace && prediction != null
          ? _detected(prediction!)
          : _noFace(),
    );
  }

  Widget _noFace() => const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.face, color: Colors.white38, size: 18),
          SizedBox(width: 8),
          Text('No face detected',
              style: TextStyle(color: Colors.white54, fontSize: 13)),
        ],
      );

  Widget _detected(EmotionPrediction p) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                p.emotion.displayName,
                style: TextStyle(
                  fontSize:   22,
                  fontWeight: FontWeight.bold,
                  color:      _color(p.emotion),
                ),
              ),
              const Spacer(),
              Text(
                '${(p.confidence * 100).toStringAsFixed(1)}%',
                style: TextStyle(
                  fontSize:   18,
                  color:      _color(p.emotion),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (p.probabilities.isNotEmpty && p.labels.isNotEmpty)
            _ProbBars(probabilities: p.probabilities, labels: p.labels),
        ],
      );

  Color _color(Emotion e) => switch (e) {
        Emotion.neutral  => Colors.white70,
        Emotion.happy    => Colors.amber,
        Emotion.surprise => Colors.tealAccent,
        Emotion.sad      => Colors.blueAccent,
        Emotion.angry    => Colors.redAccent,
        Emotion.disgust  => Colors.green,
        Emotion.fear     => Colors.deepPurpleAccent,
        Emotion.contempt => Colors.orangeAccent,
      };
}

class _ProbBars extends StatelessWidget {
  const _ProbBars({required this.probabilities, required this.labels});

  final List<double> probabilities;
  final List<String> labels;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (int i = 0;
             i < labels.length && i < probabilities.length;
             i++)
          _bar(labels[i], probabilities[i]),
      ],
    );
  }

  Widget _bar(String label, double prob) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          SizedBox(
            width: 68,
            child: Text(
              label,
              style: const TextStyle(color: Colors.white70, fontSize: 11),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value:            prob.clamp(0.0, 1.0),
                minHeight:        6,
                backgroundColor:  Colors.white12,
                valueColor: const AlwaysStoppedAnimation(Colors.cyanAccent),
              ),
            ),
          ),
          const SizedBox(width: 6),
          SizedBox(
            width: 36,
            child: Text(
              '${(prob * 100).toStringAsFixed(0)}%',
              style: const TextStyle(color: Colors.white54, fontSize: 11),
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }
}