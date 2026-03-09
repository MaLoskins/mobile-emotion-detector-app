// File: lib/features/emotion_scan/presentation/widgets/controls_bar.dart
import 'package:flutter/material.dart';
import '../../../../core/theme.dart';
import '../../application/emotion_scan_state.dart';

class ControlsBar extends StatelessWidget {
  const ControlsBar({
    super.key,
    required this.state,
    required this.onStartStop,
    required this.onToggleSmoothing,
    required this.onToggleDebug,
    required this.onAlphaChanged,
  });

  final EmotionScanState state;
  final VoidCallback onStartStop;
  final VoidCallback onToggleSmoothing;
  final VoidCallback onToggleDebug;
  final ValueChanged<double> onAlphaChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface,
        border: Border(top: BorderSide(color: AppTheme.border, width: 0.5)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // ── Smoothing ──────────────────────────────────────────
                  _ControlButton(
                    icon: state.isSmoothingEnabled
                        ? Icons.blur_on
                        : Icons.blur_off,
                    isActive: state.isSmoothingEnabled,
                    onTap: onToggleSmoothing,
                    tooltip: 'Smoothing',
                  ),

                  const SizedBox(width: 16),

                  // ── Start / Stop (primary) ─────────────────────────────
                  _PrimaryButton(
                    isRunning: state.isRunning,
                    isReady: state.isReady,
                    onTap: onStartStop,
                  ),

                  const SizedBox(width: 16),

                  // ── Debug ──────────────────────────────────────────────
                  _ControlButton(
                    icon: Icons.analytics_outlined,
                    isActive: state.showDebugPanel,
                    onTap: onToggleDebug,
                    tooltip: 'Debug',
                  ),
                ],
              ),

              // ── Alpha slider (only when smoothing is on) ──────────────
              if (state.isSmoothingEnabled) ...[
                const SizedBox(height: 4),
                _AlphaSlider(
                  value: state.smoothingAlpha,
                  onChanged: onAlphaChanged,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({
    required this.isRunning,
    required this.isReady,
    required this.onTap,
  });

  final bool isRunning;
  final bool isReady;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: isReady ? onTap : null,
      child: Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isRunning
              ? AppTheme.live.withValues(alpha:0.15)
              : AppTheme.accent.withValues(alpha:0.12),
          border: Border.all(
            color: isRunning ? AppTheme.live : AppTheme.accent,
            width: 1.5,
          ),
        ),
        child: Icon(
          isRunning ? Icons.stop_rounded : Icons.play_arrow_rounded,
          color: isRunning ? AppTheme.live : AppTheme.accent,
          size: 26,
        ),
      ),
    );
  }
}

class _ControlButton extends StatelessWidget {
  const _ControlButton({
    required this.icon,
    required this.isActive,
    required this.onTap,
    required this.tooltip,
  });

  final IconData icon;
  final bool isActive;
  final VoidCallback onTap;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isActive
                ? AppTheme.accent.withValues(alpha:0.1)
                : Colors.transparent,
          ),
          child: Icon(
            icon,
            color: isActive ? AppTheme.accent : AppTheme.textMuted,
            size: 20,
          ),
        ),
      ),
    );
  }
}

class _AlphaSlider extends StatelessWidget {
  const _AlphaSlider({
    required this.value,
    required this.onChanged,
  });

  final double value;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const SizedBox(width: 4),
        Text(
          'Smoothing',
          style: TextStyle(color: AppTheme.textMuted, fontSize: 10),
        ),
        Expanded(
          child: Slider(
            value: value,
            min: 0.05,
            max: 1.0,
            divisions: 19,
            onChanged: onChanged,
          ),
        ),
        SizedBox(
          width: 32,
          child: Text(
            value.toStringAsFixed(2),
            style: TextStyle(color: AppTheme.textMuted, fontSize: 10),
          ),
        ),
      ],
    );
  }
}
