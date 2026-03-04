// File: lib/features/emotion_scan/presentation/widgets/debug_panel.dart
import 'package:flutter/material.dart';
import '../../application/emotion_scan_state.dart';

/// Collapsible debug overlay — toggled via the bug icon in the controls bar.
class DebugPanel extends StatelessWidget {
  const DebugPanel({super.key, required this.state});

  final EmotionScanState state;

  static const _mono = TextStyle(
    fontFamily: 'monospace',
    fontSize:   11,
    color:      Colors.white,
  );
  static const _label = TextStyle(
    fontFamily: 'monospace',
    fontSize:   11,
    color:      Colors.greenAccent,
  );

  @override
  Widget build(BuildContext context) {
    return Container(
      padding:    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color:        Colors.black87,
        borderRadius: BorderRadius.circular(8),
        border:       Border.all(color: Colors.greenAccent.withOpacity(0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize:       MainAxisSize.min,
        children: [
          _row('FPS',       '${state.inferenceFps.toStringAsFixed(1)} fps'),
          _row('Face det',  '${state.faceDetectionMs.toStringAsFixed(1)} ms'),
          _row('Classif',   '${state.classificationMs.toStringAsFixed(1)} ms'),
          _row('Total est', '${(state.faceDetectionMs + state.classificationMs).toStringAsFixed(1)} ms'),
          _row('Throttle',  state.isThrottling ? '● ACTIVE' : '○ idle'),
          _row('Smoothing', state.isSmoothingEnabled
              ? 'ON  α=${state.smoothingAlpha.toStringAsFixed(2)}'
              : 'OFF'),
        ],
      ),
    );
  }

  Widget _row(String key, String val) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 1.5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('$key: ', style: _label),
            Text(val,      style: _mono),
          ],
        ),
      );
}
