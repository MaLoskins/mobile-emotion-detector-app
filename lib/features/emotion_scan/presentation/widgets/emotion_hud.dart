// File: lib/features/emotion_scan/presentation/widgets/emotion_hud.dart
import 'package:flutter/material.dart';
import '../../../../core/theme.dart';
import '../../domain/emotion_prediction.dart';

/// Collapsed by default: shows top label + confidence.
/// Tap to expand and reveal full probability distribution.
class EmotionHud extends StatefulWidget {
  const EmotionHud({
    super.key,
    this.prediction,
    required this.hasFace,
  });

  final EmotionPrediction? prediction;
  final bool hasFace;

  @override
  State<EmotionHud> createState() => _EmotionHudState();
}

class _EmotionHudState extends State<EmotionHud> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => setState(() => _expanded = !_expanded),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        width: double.infinity,
        padding: _expanded
            ? const EdgeInsets.all(20)
            : const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        decoration: AppTheme.card(),
        child: widget.hasFace && widget.prediction != null
            ? _detected(widget.prediction!)
            : _noFace(),
      ),
    );
  }

  Widget _noFace() => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.person_outline_rounded,
              color: AppTheme.textMuted, size: 18),
          const SizedBox(width: 8),
          Text('No face detected',
              style: TextStyle(color: AppTheme.textMuted, fontSize: 13)),
        ],
      );

  Widget _detected(EmotionPrediction p) {
    final color = AppTheme.labelColor(p.topIndex);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── Collapsed row (always visible) ─────────────────────────────
        Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              _formatLabel(p.topLabel),
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppTheme.textPrimary,
                letterSpacing: -0.3,
              ),
            ),
            const Spacer(),
            Text(
              '${(p.confidence * 100).toStringAsFixed(0)}%',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w300,
                color: color,
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              _expanded
                  ? Icons.keyboard_arrow_up_rounded
                  : Icons.keyboard_arrow_down_rounded,
              color: AppTheme.textMuted,
              size: 18,
            ),
          ],
        ),

        // ── Expanded: full distribution ────────────────────────────────
        if (_expanded && p.probabilities.isNotEmpty && p.labels.isNotEmpty) ...[
          const SizedBox(height: 14),
          _DistributionBars(
            probabilities: p.probabilities,
            labels: p.labels,
            topIndex: p.topIndex,
          ),
        ],
      ],
    );
  }

  /// Capitalise the first letter of a label from labels.txt.
  String _formatLabel(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return trimmed;
    return trimmed[0].toUpperCase() + trimmed.substring(1).toLowerCase();
  }
}

class _DistributionBars extends StatelessWidget {
  const _DistributionBars({
    required this.probabilities,
    required this.labels,
    required this.topIndex,
  });

  final List<double> probabilities;
  final List<String> labels;
  final int topIndex;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (int i = 0; i < labels.length && i < probabilities.length; i++)
          _bar(labels[i], probabilities[i], i, i == topIndex),
      ],
    );
  }

  Widget _bar(String label, double prob, int index, bool isTop) {
    final color = AppTheme.labelColor(index);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          SizedBox(
            width: 64,
            child: Text(
              label,
              style: TextStyle(
                color: isTop ? AppTheme.textPrimary : AppTheme.textMuted,
                fontSize: 11,
                fontWeight: isTop ? FontWeight.w500 : FontWeight.w400,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(1.5),
              child: LinearProgressIndicator(
                value: prob.clamp(0.0, 1.0),
                minHeight: 3,
                backgroundColor: AppTheme.border.withValues(alpha: 0.5),
                valueColor: AlwaysStoppedAnimation(
                  isTop ? color : color.withValues(alpha: 0.35),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 32,
            child: Text(
              '${(prob * 100).toStringAsFixed(0)}%',
              style: TextStyle(
                color: isTop ? AppTheme.textSecondary : AppTheme.textMuted,
                fontSize: 10,
              ),
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }
}
