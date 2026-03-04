// File: lib/features/emotion_scan/infrastructure/processing/image_converter.dart
import 'dart:typed_data';
import 'package:camera/camera.dart';

/// Converts a raw [CameraImage] to an interleaved RGB [Uint8List].
///
/// Supported formats
/// ─────────────────
/// • YUV_420_888 (Android) — three planes: Y, U (Cb), V (Cr).
///   Conversion uses BT.601 full-range coefficients.
///
/// • BGRA_8888 (iOS) — single plane; we swap B↔R and drop A.
///
/// FIX (camera 0.10.x API change)
/// ────────────────────────────────
/// The `camera` package Plane class does NOT expose `pixelStride`.
/// The equivalent property is `bytesPerPixel` (int? — null means the
/// platform didn't report it, default to 1 = fully-planar I420).
///
///   bytesPerPixel == 1 → I420 (fully planar, separate U and V planes)
///   bytesPerPixel == 2 → NV12 / NV21 (semi-planar, interleaved UV)
class ImageConverter {
  const ImageConverter._();

  /// Convert [image] to a flat, row-major RGB [Uint8List].
  /// Length = width × height × 3.
  static Uint8List toRgb(CameraImage image) {
    return switch (image.format.group) {
      ImageFormatGroup.yuv420   => _yuv420ToRgb(image),
      ImageFormatGroup.bgra8888 => _bgra8888ToRgb(image),
      _ => throw UnsupportedError(
              'ImageConverter: unsupported format ${image.format.group}'),
    };
  }

  // ── YUV420 → RGB ─────────────────────────────────────────────────────────
  static Uint8List _yuv420ToRgb(CameraImage img) {
    final int width  = img.width;
    final int height = img.height;

    final Uint8List yBuf = img.planes[0].bytes;
    final Uint8List uBuf = img.planes[1].bytes; // Cb (U)
    final Uint8List vBuf = img.planes[2].bytes; // Cr (V)

    final int yRowStride  = img.planes[0].bytesPerRow;
    final int uvRowStride = img.planes[1].bytesPerRow;

    // FIX: camera 0.10.x uses bytesPerPixel, not pixelStride.
    //      Null means the platform didn't report it → assume 1 (planar I420).
    //      Value 2 means semi-planar NV12/NV21 (interleaved UV pairs).
    final int uvPixStride = img.planes[1].bytesPerPixel ?? 1;

    final Uint8List out = Uint8List(width * height * 3);
    int outIdx = 0;

    for (int row = 0; row < height; row++) {
      for (int col = 0; col < width; col++) {
        final int y = yBuf[row * yRowStride + col] & 0xFF;

        // UV sub-sampled 2×2; step through chroma plane using uvPixStride.
        final int uvIdx =
            (row >> 1) * uvRowStride + (col >> 1) * uvPixStride;
        final int u = (uBuf[uvIdx] & 0xFF) - 128; // Cb
        final int v = (vBuf[uvIdx] & 0xFF) - 128; // Cr

        // BT.601 full-range integer approximation.
        final int r = (y + 1.370705 * v).round().clamp(0, 255);
        final int g = (y - 0.698001 * v - 0.337633 * u).round().clamp(0, 255);
        final int b = (y + 1.732446 * u).round().clamp(0, 255);

        out[outIdx++] = r;
        out[outIdx++] = g;
        out[outIdx++] = b;
      }
    }
    return out;
  }

  // ── BGRA8888 → RGB ────────────────────────────────────────────────────────
  // Memory layout per pixel: [B, G, R, A] at offsets +0, +1, +2, +3.
  static Uint8List _bgra8888ToRgb(CameraImage img) {
    final int width      = img.width;
    final int height     = img.height;
    final Uint8List bgra = img.planes[0].bytes;
    final int rowStride  = img.planes[0].bytesPerRow;

    final Uint8List out = Uint8List(width * height * 3);
    int outIdx = 0;

    for (int row = 0; row < height; row++) {
      for (int col = 0; col < width; col++) {
        final int src = row * rowStride + col * 4;
        out[outIdx++] = bgra[src + 2]; // R ← BGRA index 2
        out[outIdx++] = bgra[src + 1]; // G ← BGRA index 1
        out[outIdx++] = bgra[src + 0]; // B ← BGRA index 0
        // A at index 3 is discarded.
      }
    }
    return out;
  }
}
