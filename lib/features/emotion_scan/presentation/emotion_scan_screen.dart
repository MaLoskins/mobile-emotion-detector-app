// File: lib/features/emotion_scan/presentation/emotion_scan_screen.dart
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import '../../../core/theme.dart';
import '../application/emotion_scan_controller.dart';
import '../application/emotion_scan_state.dart';
import 'widgets/camera_preview_view.dart';
import 'widgets/emotion_hud.dart';
import 'widgets/debug_panel.dart';
import 'widgets/controls_bar.dart';

class EmotionScanScreen extends StatefulWidget {
  const EmotionScanScreen({super.key});

  @override
  State<EmotionScanScreen> createState() => _EmotionScanScreenState();
}

class _EmotionScanScreenState extends State<EmotionScanScreen>
    with WidgetsBindingObserver {
  late final EmotionScanController _ctrl;
  bool _wasRunningBeforePause = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ctrl = EmotionScanController();
    _ctrl.addListener(_rebuild);
    _ctrl.initialize();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycle) {
    switch (lifecycle) {
      case AppLifecycleState.inactive:
        break;
      case AppLifecycleState.paused:
        _wasRunningBeforePause = _ctrl.state.isRunning;
        _ctrl.stop();
        break;
      case AppLifecycleState.resumed:
        if (_wasRunningBeforePause && _ctrl.state.isCameraReady) {
          _ctrl.start();
        }
        _wasRunningBeforePause = false;
        break;
      case AppLifecycleState.detached:
      case AppLifecycleState.hidden:
        break;
    }
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ctrl.removeListener(_rebuild);
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = _ctrl.state;
    return Scaffold(
      backgroundColor: AppTheme.bg,
      body: SafeArea(child: _body(state)),
    );
  }

  Widget _body(EmotionScanState state) {
    if (state.errorMessage != null) {
      return _ErrorView(message: state.errorMessage!);
    }
    if (!state.isReady) {
      return _LoadingView(
        message: !state.isModelReady
            ? 'Loading model'
            : 'Initialising camera',
      );
    }
    final camCtrl = _ctrl.cameraController;
    if (camCtrl == null || !camCtrl.value.isInitialized) {
      return const _ErrorView(message: 'Camera controller unavailable');
    }

    return Column(
      children: [
        // ── Fixed header ──────────────────────────────────────────────────
        _Header(state: state),

        // ── Fixed camera card ─────────────────────────────────────────────
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
          child: _CameraCard(controller: camCtrl, state: state),
        ),

        // ── Divider between fixed camera and scrollable area ─────────────
        Container(
          height: 0.5,
          margin: const EdgeInsets.symmetric(horizontal: 20),
          color: AppTheme.border,
        ),

        // ── Scrollable content below camera ───────────────────────────────
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              children: [
                EmotionHud(
                  prediction: state.prediction,
                  hasFace: state.faceResult != null,
                ),

                if (state.showDebugPanel) ...[
                  const SizedBox(height: 12),
                  DebugPanel(state: state),
                ],

                const SizedBox(height: 16),
                _FutureModuleSlot(),
              ],
            ),
          ),
        ),

        // ── Fixed bottom controls ─────────────────────────────────────────
        ControlsBar(
          state: state,
          onStartStop: () =>
              state.isRunning ? _ctrl.stop() : _ctrl.start(),
          onToggleSmoothing: _ctrl.toggleSmoothing,
          onToggleDebug: _ctrl.toggleDebugPanel,
          onAlphaChanged: _ctrl.setSmoothingAlpha,
        ),
      ],
    );
  }
}

// ── Header ─────────────────────────────────────────────────────────────────

class _Header extends StatelessWidget {
  const _Header({required this.state});
  final EmotionScanState state;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
      child: Row(
        children: [
          const Text(
            'Emotion Scanner',
            style: TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 18,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(width: 10),
          _StatusDot(isRunning: state.isRunning),
          const Spacer(),
        ],
      ),
    );
  }
}

class _StatusDot extends StatelessWidget {
  const _StatusDot({required this.isRunning});
  final bool isRunning;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isRunning ? AppTheme.live : AppTheme.stopped,
          ),
        ),
        const SizedBox(width: 5),
        Text(
          isRunning ? 'Live' : 'Idle',
          style: TextStyle(
            color: isRunning ? AppTheme.live : AppTheme.stopped,
            fontSize: 11,
            fontWeight: FontWeight.w500,
            letterSpacing: 0.5,
          ),
        ),
      ],
    );
  }
}

// ── Camera card ────────────────────────────────────────────────────────────

class _CameraCard extends StatelessWidget {
  const _CameraCard({required this.controller, required this.state});
  final CameraController controller;
  final EmotionScanState state;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: AppTheme.card(radius: 20),
      clipBehavior: Clip.antiAlias,
      child: AspectRatio(
        aspectRatio: 4 / 3,
        child: CameraPreviewView(controller: controller, state: state),
      ),
    );
  }
}

// ── Future module placeholder ──────────────────────────────────────────────

class _FutureModuleSlot extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
      decoration: BoxDecoration(
        color: AppTheme.surface.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppTheme.border.withValues(alpha: 0.3),
          width: 0.5,
        ),
      ),
      child: const Column(
        children: [
          Icon(Icons.add_rounded, color: AppTheme.textMuted, size: 22),
          SizedBox(height: 6),
          Text(
            'More features coming soon',
            style: TextStyle(
              color: AppTheme.textMuted,
              fontSize: 12,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Loading / Error views ──────────────────────────────────────────────────

class _LoadingView extends StatelessWidget {
  const _LoadingView({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppTheme.accent,
              ),
            ),
            const SizedBox(height: 16),
            Text(message,
                style: const TextStyle(
                    color: AppTheme.textSecondary, fontSize: 13)),
          ],
        ),
      );
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline,
                  color: AppTheme.live, size: 36),
              const SizedBox(height: 14),
              Text(message,
                  style: const TextStyle(
                      color: AppTheme.textSecondary, fontSize: 13),
                  textAlign: TextAlign.center),
            ],
          ),
        ),
      );
}
