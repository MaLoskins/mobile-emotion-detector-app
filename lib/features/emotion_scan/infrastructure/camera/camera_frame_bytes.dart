// File: lib/features/emotion_scan/infrastructure/camera/camera_frame_bytes.dart
//
// A fully-owned copy of a CameraImage's plane data.
//
// Why this exists
// ───────────────
// CameraImage.planes[i].bytes are zero-copy views into native Android
// ImageReader buffers. Those buffers belong to the camera subsystem's fixed
// pool (typically 4 buffers). Once a buffer is acquired, it stays acquired
// until the Dart GC finalises the CameraImage — which can be hundreds of ms
// after the frame arrives. When all pool buffers are held, the camera
// silently drops new frames ("Image buffer dropped by GC").
//
// CameraFrameBytes copies every plane's bytes synchronously into ordinary
// Dart heap memory, allowing the native buffer to be freed immediately.
// The cost is O(frame size) copying (~720×480×1.5 ≈ 518 KB) but this is
// fast (~1 ms) and happens on the platform thread before any awaits.
import 'dart:typed_data';
import 'package:camera/camera.dart';
import 'camera_frame.dart';

class PlaneBytes {
  const PlaneBytes({
    required this.bytes,
    required this.bytesPerRow,
    required this.bytesPerPixel,
  });

  final Uint8List bytes;
  final int       bytesPerRow;
  final int       bytesPerPixel; // 0 when camera didn't report (treat as 1)
}

/// Fully-owned, Dart-heap copy of a [CameraFrame]'s image data.
class CameraFrameBytes {
  const CameraFrameBytes({
    required this.planes,
    required this.width,
    required this.height,
    required this.formatGroup,
    required this.sensorOrientation,
    required this.isFrontCamera,
  });

  final List<PlaneBytes>  planes;
  final int               width;
  final int               height;
  final ImageFormatGroup  formatGroup;
  final int               sensorOrientation;
  final bool              isFrontCamera;

  /// Copy every plane's byte data synchronously.
  /// Call this at the very start of the pipeline — before any await.
  factory CameraFrameBytes.copyFrom(CameraFrame frame) {
    final planes = frame.image.planes.map((p) => PlaneBytes(
      // Uint8List.fromList copies the underlying data.
      bytes:         Uint8List.fromList(p.bytes),
      bytesPerRow:   p.bytesPerRow,
      bytesPerPixel: p.bytesPerPixel ?? 1,
    )).toList(growable: false);

    return CameraFrameBytes(
      planes:            planes,
      width:             frame.image.width,
      height:            frame.image.height,
      formatGroup:       frame.image.format.group,
      sensorOrientation: frame.sensorOrientation,
      isFrontCamera:     frame.isFrontCamera,
    );
  }
}
