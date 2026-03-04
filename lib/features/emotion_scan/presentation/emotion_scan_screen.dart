// File: lib/features/emotion_scan/presentation/emotion_scan_screen.dart
import 'package:flutter/material.dart';
import '../application/emotion_scan_controller.dart';
import '../application/emotion_scan_state.dart';
import 'widgets/camera_preview_view.dart';
import 'widgets/emotion_hud.dart';
import 'widgets/debug_panel.dart';
import 'widgets/controls_bar.dart';

/// Root screen. Creates and owns [EmotionScanController].
class EmotionScanScreen extends StatefulWidget {
  const EmotionScanScreen({super.key});

  @override
  State<EmotionScanScreen> createState() => _EmotionScanScreenState();
}

class _EmotionScanScreenState extends State<EmotionScanScreen>
    with WidgetsBindingObserver {
  late final EmotionScanController _ctrl;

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
    // Pause stream when app goes to background; resume when foregrounded.
    switch (lifecycle) {
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
        _ctrl.stop();
        break;
      case AppLifecycleState.resumed:
        if (_ctrl.state.isCameraReady) _ctrl.start();
        break;
      default:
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

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final state = _ctrl.state;

    return Scaffold(
      backgroundColor: Colors.black,
      body: _body(state),
    );
  }

  Widget _body(EmotionScanState state) {
    if (state.errorMessage != null) {
      return _ErrorView(message: state.errorMessage!);
    }

    if (!state.isReady) {
      return _LoadingView(
        message: !state.isModelReady
            ? 'Loading emotion model…'
            : 'Initialising camera…',
      );
    }

    final camCtrl = _ctrl.cameraController;
    if (camCtrl == null || !camCtrl.value.isInitialized) {
      return const _ErrorView(message: 'Camera controller unavailable');
    }

    return Column(
      children: [
        // ── Preview + overlays ─────────────────────────────────────────────
        Expanded(
          child: Stack(
            children: [
              CameraPreviewView(controller: camCtrl, state: state),
              // HUD: emotion label + confidence + prob bars.
              Positioned(
                left: 12, right: 12, bottom: 12,
                child: EmotionHud(
                  prediction: state.prediction,
                  hasFace:    state.faceResult != null,
                ),
              ),
              // Debug panel (top-right, toggle via controls).
              if (state.showDebugPanel)
                Positioned(
                  top: 48, right: 12,
                  child: DebugPanel(state: state),
                ),
              // Status badge (top-left).
              Positioned(
                top: 48, left: 12,
                child: _StatusBadge(state: state),
              ),
            ],
          ),
        ),
        // ── Controls ────────────────────────────────────────────────────────
        ControlsBar(
          state:             state,
          onStartStop:       () => state.isRunning ? _ctrl.stop() : _ctrl.start(),
          onToggleSmoothing: _ctrl.toggleSmoothing,
          onToggleDebug:     _ctrl.toggleDebugPanel,
          onAlphaChanged:    _ctrl.setSmoothingAlpha,
        ),
      ],
    );
  }
}

// ── Supporting widgets ─────────────────────────────────────────────────────

class _LoadingView extends StatelessWidget {
  const _LoadingView({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(color: Colors.cyanAccent),
            const SizedBox(height: 16),
            Text(message,
                style: const TextStyle(color: Colors.white60, fontSize: 14)),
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
                  color: Colors.redAccent, size: 52),
              const SizedBox(height: 14),
              Text(
                message,
                style: const TextStyle(color: Colors.white60, fontSize: 14),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              const Text(
                'Check camera permissions and model file placement.',
                style: TextStyle(color: Colors.white38, fontSize: 12),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.state});
  final EmotionScanState state;

  @override
  Widget build(BuildContext context) {
    final (label, color) = state.isRunning
        ? ('● LIVE', Colors.redAccent)
        : ('■ STOPPED', Colors.white38);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color:        Colors.black54,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          color:      color,
          fontSize:   11,
          fontWeight: FontWeight.bold,
          letterSpacing: 1,
        ),
      ),
    );
  }
}
