// File: lib/features/emotion_scan/infrastructure/camera/camera_service.dart
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import '../../../../core/logger.dart';
import '../../../../core/result.dart';
import 'camera_frame.dart';

/// Owns the [CameraController] lifecycle.
///
/// Responsibilities:
///   - Enumerate cameras and select the front-facing one.
///   - Initialise the controller with the correct image format.
///   - Start/stop the image stream.
///   - Provide the controller for the preview widget.
class CameraService {
  CameraService() : _log = const AppLogger('CameraService');

  final AppLogger _log;
  CameraController? _controller;
  bool _isFront    = true;
  bool _isStreaming = false;

  CameraController? get controller  => _controller;
  bool get isStreaming               => _isStreaming;

  // ── Initialise ──────────────────────────────────────────────────────────

  Future<Result<void>> initialise() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) return const Err('No cameras found on device');

      // Prefer front camera; fall back to first available.
      final CameraDescription cam = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );
      _isFront = cam.lensDirection == CameraLensDirection.front;

      // Image format:
      //   Android → YUV_420_888 (yuv420)
      //   iOS     → BGRA_8888   (bgra8888)
      //
      // ResolutionPreset.medium targets 720p on most devices — a good
      // balance between face detection accuracy and CPU budget.
      _controller = CameraController(
        cam,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: defaultTargetPlatform == TargetPlatform.android
            ? ImageFormatGroup.yuv420
            : ImageFormatGroup.bgra8888,
      );

      await _controller!.initialize();
      _log.d('Initialised — lens=${cam.lensDirection}, '
          'sensor=${cam.sensorOrientation}°, '
          'preview=${_controller!.value.previewSize}');
      return const Ok(null);
    } on CameraException catch (e, st) {
      _log.e('CameraException during init', e, st);
      return Err('Camera init failed: ${e.description}', e, st);
    } catch (e, st) {
      _log.e('Unexpected error during init', e, st);
      return Err('Camera init failed: $e', e, st);
    }
  }

  // ── Stream ──────────────────────────────────────────────────────────────

  Future<Result<void>> startStream(void Function(CameraFrame) onFrame) async {
    if (_controller == null || !_controller!.value.isInitialized) {
      return const Err('Camera not initialised — call initialise() first');
    }
    if (_isStreaming) return const Ok(null); // idempotent

    try {
      final int sensorOrientation =
          _controller!.description.sensorOrientation;

      await _controller!.startImageStream((CameraImage image) {
        // This callback fires on the camera plugin thread (~30 fps).
        // The FrameProcessor's RateLimiter will drop excess frames.
        onFrame(CameraFrame(
          image: image,
          sensorOrientation: sensorOrientation,
          isFrontCamera: _isFront,
        ));
      });

      _isStreaming = true;
      _log.d('Image stream started');
      return const Ok(null);
    } on CameraException catch (e, st) {
      _log.e('startStream failed', e, st);
      return Err('Stream start failed: ${e.description}', e, st);
    }
  }

  Future<void> stopStream() async {
    if (!_isStreaming) return;
    try {
      await _controller?.stopImageStream();
    } catch (_) {}
    _isStreaming = false;
    _log.d('Image stream stopped');
  }

  Future<void> dispose() async {
    await stopStream();
    await _controller?.dispose();
    _controller = null;
    _log.d('CameraService disposed');
  }
}
