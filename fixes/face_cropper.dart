// File: lib/features/emotion_scan/infrastructure/processing/face_cropper.dart
import 'dart:typed_data';
import 'dart:ui' show Rect;
import '../../../../core/constants.dart';
import '../vision/face_detection_result.dart';

/// Crops the face ROI from a full-frame RGB or grayscale buffer and produces
/// a flat Float32List ready for TFLite inference.
///
/// Output tensor shape: [1 × inputSize × inputSize × inputChannels] row-major,
/// pixels normalised to [0.0, 1.0].
///
/// Channel handling (controlled by AppConstants.inputChannels)
/// ─────────────────────────────────────────────────────────────
///   inputChannels == 3  →  input rgbBytes is RGB (3 bytes/pixel)
///                          output keeps 3 float channels: R, G, B
///
///   inputChannels == 1  →  input rgbBytes is RGB (3 bytes/pixel)
///                          output is the luminance (grayscale) value
///                          computed as the BT.601 weighted average:
///                            Y = 0.299R + 0.587G + 0.114B
///
/// Resize algorithm: nearest-neighbour — fast, sufficient for emotion
/// classification where expression shape matters more than fine texture.
class FaceCropper {
  const FaceCropper._();

  /// [rgbBytes]    flat RGB Uint8List, row-major, 3 bytes/pixel.
  /// [frameWidth]  full-frame width in pixels.
  /// [frameHeight] full-frame height in pixels.
  /// [face]        detection result — bounding box in image pixel coords.
  ///
  /// Returns a Float32List of length:
  ///   inputSize × inputSize × inputChannels
  static Float32List cropAndResize(
    Uint8List rgbBytes,
    int frameWidth,
    int frameHeight,
    FaceDetectionResult face,
  ) {
    final int    S    = AppConstants.modelInputSize; // 128
    final int    C    = AppConstants.inputChannels;  // 1 (grayscale)
    final Rect   box  = face.boundingBox;

    final int x0 = box.left.round().clamp(0, frameWidth  - 1);
    final int y0 = box.top.round().clamp(0, frameHeight - 1);
    final int x1 = box.right.round().clamp(1, frameWidth);
    final int y1 = box.bottom.round().clamp(1, frameHeight);

    final int    cropW  = (x1 - x0).clamp(1, frameWidth);
    final int    cropH  = (y1 - y0).clamp(1, frameHeight);
    final double scaleX = cropW / S;
    final double scaleY = cropH / S;

    final Float32List out = Float32List(S * S * C);
    int outIdx = 0;

    for (int row = 0; row < S; row++) {
      for (int col = 0; col < S; col++) {
        final int srcX =
            (x0 + (col * scaleX).floor()).clamp(0, frameWidth  - 1);
        final int srcY =
            (y0 + (row * scaleY).floor()).clamp(0, frameHeight - 1);

        // Base index into the RGB source buffer (3 bytes per pixel).
        final int pixIdx = (srcY * frameWidth + srcX) * 3;

        if (C == 1) {
          // ── Grayscale ─────────────────────────────────────────────────
          // BT.601 luminance: Y = 0.299R + 0.587G + 0.114B
          final double luma =
              (rgbBytes[pixIdx]     * 0.299 +
               rgbBytes[pixIdx + 1] * 0.587 +
               rgbBytes[pixIdx + 2] * 0.114) / 255.0;
          out[outIdx++] = luma;
        } else {
          // ── RGB (C == 3) ──────────────────────────────────────────────
          out[outIdx++] = rgbBytes[pixIdx]     / 255.0; // R
          out[outIdx++] = rgbBytes[pixIdx + 1] / 255.0; // G
          out[outIdx++] = rgbBytes[pixIdx + 2] / 255.0; // B
        }
      }
    }
    return out;
  }
}
