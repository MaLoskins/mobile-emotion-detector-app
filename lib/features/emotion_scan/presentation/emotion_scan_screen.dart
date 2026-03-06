// File: lib/features/emotion_scan/presentation/emotion_scan_screen.dart
//
// FIX: pipeline restart loop
// ──────────────────────────
// The original code called _ctrl.stop() on BOTH AppLifecycleState.inactive
// AND AppLifecycleState.paused. On Android, `inactive` is fired very
// frequently — any time system UI appears (status bar, nav bar, permission
// dialogs, notification shade). This caused the camera stream to tear down
// and restart dozens of times per session, producing the repeated:
//   "Image stream stopped → Pipeline stopped → Image stream started → Pipeline started"
// log pattern and all the associated "EglImage dataspace changed" / 
// "Surface.release" / "CameraDeviceImpl.waitUntilIdle()" warnings.
//
// Fix: only stop on `paused` (app is actually backgrounded). Record whether
// the pipeline was running before pausing so we can correctly restore it
// on `resumed` without force-starting when the user had manually stopped.

import 'package:flutter/material.dart';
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

  /// True if the pipeline was running when the app was paused.
  /// Used to restore the correct running state on resume.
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
      // `inactive` fires whenever system UI overlaps (status bar, nav bar,
      // permission dialogs). DO NOT stop the pipeline here — it would cause
      // continuous stop/start churn during normal use.
      case AppLifecycleState.inactive:
        break;

      // `paused` means the app is actually backgrounded (home button,
      // task switcher, incoming call taking over the screen).
      // Stop the pipeline to release camera resources.
      case AppLifecycleState.paused:
        _wasRunningBeforePause = _ctrl.state.isRunning;
        _ctrl.stop();
        break;

      // `resumed` fires when the app comes back to the foreground.
      // Only restart if the pipeline was running before we paused it.
      case AppLifecycleState.resumed:
        if (_wasRunningBeforePause && _ctrl.state.isCameraReady) {
          _ctrl.start();
        }
        _wasRunningBeforePause = false;
        break;

      // `detached` — app process is about to die; nothing to do.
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
        Expanded(
          child: Stack(
            children: [
              CameraPreviewView(controller: camCtrl, state: state),
              Positioned(
                left: 12, right: 12, bottom: 12,
                child: EmotionHud(
                  prediction: state.prediction,
                  hasFace:    state.faceResult != null,
                ),
              ),
              if (state.showDebugPanel)
                Positioned(
                  top: 48, right: 12,
                  child: DebugPanel(state: state),
                ),
              Positioned(
                top: 48, left: 12,
                child: _StatusBadge(state: state),
              ),
            ],
          ),
        ),
        ControlsBar(
          state:             state,
          onStartStop:       () =>
              state.isRunning ? _ctrl.stop() : _ctrl.start(),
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
              Text(message,
                  style:
                      const TextStyle(color: Colors.white60, fontSize: 14),
                  textAlign: TextAlign.center),
              const SizedBox(height: 8),
              const Text(
                'Check camera permissions and model file placement.',
                style:
                    TextStyle(color: Colors.white38, fontSize: 12),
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
      child: Text(label,
          style: TextStyle(
            color:       color,
            fontSize:    11,
            fontWeight:  FontWeight.bold,
            letterSpacing: 1,
          )),
    );
  }
}
