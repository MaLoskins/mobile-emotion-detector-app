// File: lib/features/emotion_scan/infrastructure/vision/face_detection_result.dart
import 'dart:ui';
import 'package:flutter/foundation.dart';

/// Output of a single ML Kit face detection pass.
///
/// [boundingBox] is in the **raw image pixel coordinate** space
/// (i.e. before any rotation is applied). The painter uses
/// [sensorOrientation] and [isFrontCamera] to transform it into
/// display/canvas coordinates.
@immutable
class FaceDetectionResult {
  const FaceDetectionResult({
    required this.boundingBox,
    required this.imageWidth,
    required this.imageHeight,
    required this.sensorOrientation,
    required this.isFrontCamera,
  });

  /// Face bounding box in raw image pixel coordinates (pre-rotation).
  final Rect boundingBox;

  /// Dimensions of the raw image (pre-rotation).
  final int imageWidth;
  final int imageHeight;

  /// Physical sensor rotation: 0 | 90 | 180 | 270.
  final int sensorOrientation;

  /// True if captured from the front (selfie) camera.
  final bool isFrontCamera;
}
