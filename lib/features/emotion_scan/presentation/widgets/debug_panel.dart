// File: lib/features/emotion_scan/presentation/widgets/debug_panel.dart
import 'package:flutter/material.dart';
import '../../../../core/theme.dart';
import '../../application/emotion_scan_state.dart';

class DebugPanel extends StatelessWidget {
  const DebugPanel({super.key, required this.state});

  final EmotionScanState state;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: AppTheme.card(radius: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Diagnostics',
            style: TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 8),
          _row('FPS', '${state.inferenceFps.toStringAsFixed(1)}'),
          _row('Face det', '${state.faceDetectionMs.toStringAsFixed(1)} ms'),
          _row('Classify', '${state.classificationMs.toStringAsFixed(1)} ms'),
          _row('Total',
              '${(state.faceDetectionMs + state.classificationMs).toStringAsFixed(1)} ms'),
          _row('Throttle', state.isThrottling ? 'Active' : 'Idle'),
          _row('Smoothing',
              state.isSmoothingEnabled
                  ? 'On  a=${state.smoothingAlpha.toStringAsFixed(2)}'
                  : 'Off'),
        ],
      ),
    );
  }

  Widget _row(String key, String val) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 64,
              child: Text(
                key,
                style: TextStyle(
                  color: AppTheme.textMuted,
                  fontSize: 11,
                  fontFamily: 'monospace',
                ),
              ),
            ),
            Text(
              val,
              style: TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 11,
                fontFamily: 'monospace',
              ),
            ),
          ],
        ),
      );
}
