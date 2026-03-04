// File: lib/features/emotion_scan/infrastructure/processing/image_resizer.dart
import 'dart:typed_data';

/// Nearest-neighbour resize of a flat row-major RGB [Uint8List].
///
/// Used independently from [FaceCropper] if you need to resize a full
/// frame (e.g. for debugging or alternative preprocessing paths).
class ImageResizer {
  const ImageResizer._();

  /// Resize [src] from [srcW]×[srcH] to [dstSize]×[dstSize].
  /// Returns a new flat RGB buffer; length = dstSize × dstSize × 3.
  static Uint8List resizeRgb(
      Uint8List src, int srcW, int srcH, int dstSize) {
    final dst = Uint8List(dstSize * dstSize * 3);
    final double sx = srcW / dstSize;
    final double sy = srcH / dstSize;

    for (int r = 0; r < dstSize; r++) {
      for (int c = 0; c < dstSize; c++) {
        final int srcX = (c * sx).floor().clamp(0, srcW - 1);
        final int srcY = (r * sy).floor().clamp(0, srcH - 1);
        final int si   = (srcY * srcW + srcX) * 3;
        final int di   = (r * dstSize + c) * 3;
        dst[di]     = src[si];
        dst[di + 1] = src[si + 1];
        dst[di + 2] = src[si + 2];
      }
    }
    return dst;
  }
}
