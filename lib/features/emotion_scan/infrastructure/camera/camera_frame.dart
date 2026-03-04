// File: lib/features/emotion_scan/infrastructure/camera/camera_frame.dart
import 'package:camera/camera.dart';

/// A single camera frame plus the metadata the pipeline needs.
class CameraFrame {
  const CameraFrame({
    required this.image,
    required this.sensorOrientation,
    required this.isFrontCamera,
  });

  final CameraImage image;

  /// Physical sensor rotation in degrees: 0 | 90 | 180 | 270.
  ///
  /// Android front camera is typically 270.
  /// iOS front camera is typically 0.
  final int sensorOrientation;

  /// Whether the frame came from the front (selfie) camera.
  /// Used to mirror the face-box overlay horizontally.
  final bool isFrontCamera;
}
