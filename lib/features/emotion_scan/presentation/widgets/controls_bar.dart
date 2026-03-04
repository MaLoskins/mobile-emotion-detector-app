// File: lib/features/emotion_scan/presentation/widgets/controls_bar.dart
import 'package:flutter/material.dart';
import '../../application/emotion_scan_state.dart';

/// Bottom action bar: Start/Stop, Smoothing toggle + alpha slider, Debug toggle.
class ControlsBar extends StatelessWidget {
  const ControlsBar({
    super.key,
    required this.state,
    required this.onStartStop,
    required this.onToggleSmoothing,
    required this.onToggleDebug,
    required this.onAlphaChanged,
  });

  final EmotionScanState     state;
  final VoidCallback         onStartStop;
  final VoidCallback         onToggleSmoothing;
  final VoidCallback         onToggleDebug;
  final ValueChanged<double> onAlphaChanged;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        color:   Colors.black87,
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _topRow(context),
            if (state.isSmoothingEnabled) _alphaSlider(),
          ],
        ),
      ),
    );
  }

  Widget _topRow(BuildContext context) => Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          // ── Start / Stop ────────────────────────────────────────────────
          ElevatedButton.icon(
            onPressed: state.isReady ? onStartStop : null,
            icon:  Icon(state.isRunning
                ? Icons.stop_circle_outlined
                : Icons.play_circle_outlined),
            label: Text(state.isRunning ? 'Stop' : 'Start'),
            style: ElevatedButton.styleFrom(
              backgroundColor: state.isRunning
                  ? Colors.redAccent
                  : Colors.cyanAccent,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            ),
          ),
          // ── Smoothing toggle ─────────────────────────────────────────────
          Tooltip(
            message: state.isSmoothingEnabled
                ? 'Smoothing ON — tap to disable'
                : 'Smoothing OFF — tap to enable',
            child: IconButton(
              onPressed: onToggleSmoothing,
              icon: Icon(
                state.isSmoothingEnabled ? Icons.blur_on : Icons.blur_off,
                color: state.isSmoothingEnabled
                    ? Colors.cyanAccent
                    : Colors.white38,
                size: 28,
              ),
            ),
          ),
          // ── Debug panel toggle ───────────────────────────────────────────
          Tooltip(
            message: 'Toggle debug panel',
            child: IconButton(
              onPressed: onToggleDebug,
              icon: Icon(
                Icons.analytics_outlined,
                color: state.showDebugPanel
                    ? Colors.greenAccent
                    : Colors.white38,
                size: 28,
              ),
            ),
          ),
        ],
      );

  Widget _alphaSlider() => Row(
        children: [
          const SizedBox(width: 4),
          const Text('α',
              style: TextStyle(color: Colors.white54, fontSize: 12)),
          Expanded(
            child: Slider(
              value:     state.smoothingAlpha,
              min:       0.05,
              max:       1.0,
              divisions: 19,
              label:     state.smoothingAlpha.toStringAsFixed(2),
              onChanged: onAlphaChanged,
            ),
          ),
          SizedBox(
            width: 36,
            child: Text(
              state.smoothingAlpha.toStringAsFixed(2),
              style: const TextStyle(color: Colors.white54, fontSize: 11),
            ),
          ),
        ],
      );
}
