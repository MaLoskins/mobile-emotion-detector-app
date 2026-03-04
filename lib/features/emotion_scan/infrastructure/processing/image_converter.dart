// File: lib/features/emotion_scan/infrastructure/processing/image_converter.dart
//
// Updated to accept CameraFrameBytes (pre-copied plane data) instead of
// the raw CameraImage. The conversion logic is identical; only the input
// type changed so we no longer hold native ImageReader buffers open.

import 'dart:typed_data';
import 'package:camera/camera.dart';
import '../camera/camera_frame_bytes.dart';

class ImageConverter {
  const ImageConverter._();

  /// Convert pre-copied [CameraFrameBytes] to flat row-major RGB.
  /// Length = width × height × 3.
  static Uint8List toRgbFromBytes(CameraFrameBytes frame) {
    return switch (frame.formatGroup) {
      ImageFormatGroup.yuv420   => _yuv420ToRgb(frame),
      ImageFormatGroup.bgra8888 => _bgra8888ToRgb(frame),
      _ => throw UnsupportedError(
              'ImageConverter: unsupported format ${frame.formatGroup}'),
    };
  }

  // ── YUV420 → RGB ──────────────────────────────────────────────────────────
  static Uint8List _yuv420ToRgb(CameraFrameBytes frame) {
    final int w = frame.width;
    final int h = frame.height;

    final Uint8List yBuf = frame.planes[0].bytes;
    final Uint8List uBuf = frame.planes[1].bytes;
    final Uint8List vBuf = frame.planes[2].bytes;

    final int yRowStride  = frame.planes[0].bytesPerRow;
    final int uvRowStride = frame.planes[1].bytesPerRow;
    final int uvPixStride = frame.planes[1].bytesPerPixel; // 1=I420, 2=NV12/21

    final Uint8List out = Uint8List(w * h * 3);
    int outIdx = 0;

    for (int row = 0; row < h; row++) {
      for (int col = 0; col < w; col++) {
        final int y = yBuf[row * yRowStride + col] & 0xFF;

        final int uvIdx = (row >> 1) * uvRowStride + (col >> 1) * uvPixStride;
        final int u = (uBuf[uvIdx] & 0xFF) - 128;
        final int v = (vBuf[uvIdx] & 0xFF) - 128;

        // BT.601 full-range.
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
  static Uint8List _bgra8888ToRgb(CameraFrameBytes frame) {
    final int w         = frame.width;
    final int h         = frame.height;
    final Uint8List bgra = frame.planes[0].bytes;
    final int rowStride  = frame.planes[0].bytesPerRow;

    final Uint8List out = Uint8List(w * h * 3);
    int outIdx = 0;

    for (int row = 0; row < h; row++) {
      for (int col = 0; col < w; col++) {
        final int src = row * rowStride + col * 4;
        out[outIdx++] = bgra[src + 2]; // R
        out[outIdx++] = bgra[src + 1]; // G
        out[outIdx++] = bgra[src + 0]; // B
      }
    }
    return out;
  }
}
