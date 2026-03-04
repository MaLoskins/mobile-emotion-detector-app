// File: lib/features/emotion_scan/infrastructure/processing/face_cropper.dart
import 'dart:typed_data';
import 'dart:ui' show Rect;
import '../../../../core/constants.dart';
import '../vision/face_detection_result.dart';

/// Crops the face ROI from a full-frame RGB buffer and produces a flat
/// Float32List ready for TFLite: [1 × inputSize × inputSize × 3], row-major,
/// values normalised to [0.0, 1.0].
///
/// Resize algorithm: nearest-neighbour (fast, good enough for emotion
/// classification where texture detail matters less than expression shape).
class FaceCropper {
  const FaceCropper._();

  /// [rgbBytes]   flat RGB Uint8List, row-major, 3 bytes/pixel.
  /// [frameWidth] full-frame width in pixels.
  /// [frameHeight] full-frame height in pixels.
  /// [face]       detection result — bounding box in image pixel coords.
  ///
  /// Returns a flat Float32List of length [ModelConfig.flatInputLength]:
  ///   index = (row * inputSize + col) * 3 + channel
  static Float32List cropAndResize(
    Uint8List rgbBytes,
    int frameWidth,
    int frameHeight,
    FaceDetectionResult face,
  ) {
    final int inputSize = AppConstants.modelInputSize;
    final Rect box      = face.boundingBox;

    // Clamp crop window to frame boundaries.
    final int x0 = box.left.round().clamp(0, frameWidth  - 1);
    final int y0 = box.top.round().clamp(0, frameHeight - 1);
    final int x1 = box.right.round().clamp(1, frameWidth);
    final int y1 = box.bottom.round().clamp(1, frameHeight);

    final int cropW = (x1 - x0).clamp(1, frameWidth);
    final int cropH = (y1 - y0).clamp(1, frameHeight);

    final double scaleX = cropW / inputSize;
    final double scaleY = cropH / inputSize;

    final Float32List out = Float32List(inputSize * inputSize * 3);
    int outIdx = 0;

    for (int row = 0; row < inputSize; row++) {
      for (int col = 0; col < inputSize; col++) {
        // Nearest-neighbour source pixel in full-frame coordinates.
        final int srcX =
            (x0 + (col * scaleX).floor()).clamp(0, frameWidth  - 1);
        final int srcY =
            (y0 + (row * scaleY).floor()).clamp(0, frameHeight - 1);

        final int pixIdx = (srcY * frameWidth + srcX) * 3;

        // Normalise uint8 [0, 255] → float32 [0.0, 1.0].
        out[outIdx++] = rgbBytes[pixIdx]     / 255.0; // R
        out[outIdx++] = rgbBytes[pixIdx + 1] / 255.0; // G
        out[outIdx++] = rgbBytes[pixIdx + 2] / 255.0; // B
      }
    }
    return out;
  }
}
