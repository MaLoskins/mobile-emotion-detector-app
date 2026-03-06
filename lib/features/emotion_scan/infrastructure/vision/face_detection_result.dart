// File: lib/features/emotion_scan/infrastructure/vision/face_detection_result.dart
import 'dart:ui';
import 'package:flutter/foundation.dart';

/// Output of a single ML Kit face detection pass.
///
/// Coordinate spaces — read carefully
/// ───────────────────────────────────
/// ML Kit receives our raw sensor bytes plus a rotation hint
/// (InputImageRotation.rotation270deg for this Samsung device).
/// Internally it conceptually rotates the image to "upright" orientation
/// before running detection, and returns bounding boxes in that
/// **rotated (display-upright) coordinate space**.
///
/// The raw frame arriving from the camera sensor is LANDSCAPE (720×480).
/// After 270° CW rotation it becomes PORTRAIT (480×720).
///
/// Therefore [boundingBox] is expressed in portrait display coordinates:
///   x ∈ [0, imageHeight)   (480 px wide in portrait)
///   y ∈ [0, imageWidth )   (720 px tall in portrait)
///
/// To crop correctly from the raw YUV→RGB buffer (which is still in
/// landscape sensor coordinates), call [toRawSensorCoords] first.
@immutable
class FaceDetectionResult {
  const FaceDetectionResult({
    required this.boundingBox,
    required this.imageWidth,
    required this.imageHeight,
    required this.sensorOrientation,
    required this.isFrontCamera,
  });

  /// Face bounding box in ML Kit's OUTPUT coordinate space.
  ///
  /// For a 270°-rotated sensor this is portrait (480×720) space, NOT the
  /// raw landscape (720×480) sensor frame space.
  final Rect boundingBox;

  /// Width of the RAW (pre-rotation) sensor frame in pixels. = 720
  final int imageWidth;

  /// Height of the RAW (pre-rotation) sensor frame in pixels. = 480
  final int imageHeight;

  /// Sensor rotation in degrees: 0 | 90 | 180 | 270.
  final int sensorOrientation;

  /// True when captured from the front (selfie) camera.
  final bool isFrontCamera;

  // ── Coordinate transform ───────────────────────────────────────────────

  /// Returns [boundingBox] converted to RAW sensor frame pixel coordinates.
  ///
  /// Use this result to index into the YUV→RGB flat byte buffer, which is
  /// always in the raw (unrotated, unmirrored) sensor frame coordinate space.
  ///
  /// Derivation (sensor orientation 270°, raw frame W×H = 720×480)
  /// ─────────────────────────────────────────────────────────────
  /// 270° CW rotation maps raw → display as:
  ///   x_d = y_r
  ///   y_d = W − 1 − x_r
  ///
  /// Inverse (display → raw):
  ///   x_r = W − 1 − y_d
  ///   y_r = x_d
  ///
  /// For a display bounding box (dx0, dy0, dx1, dy1):
  ///   raw_left   = W − 1 − dy1   (= W−1 − display_bottom)
  ///   raw_top    = dx0            (= display_left)
  ///   raw_right  = W − 1 − dy0   (= W−1 − display_top)
  ///   raw_bottom = dx1            (= display_right)
  ///
  /// Similar derivations apply for 90°, 180°, 0°.
  ///
  /// Front-camera mirroring is NOT applied here because the raw CameraImage
  /// bytes are unmirrored at the sensor level — the mirror is only a display
  /// transform applied by the camera preview widget.
  Rect toRawSensorCoords() {
    final double W  = imageWidth.toDouble();   // 720
    final double H  = imageHeight.toDouble();  // 480
    final double dx0 = boundingBox.left;
    final double dy0 = boundingBox.top;
    final double dx1 = boundingBox.right;
    final double dy1 = boundingBox.bottom;

    final Rect raw = switch (sensorOrientation) {
      // ── 270° CW rotation ────────────────────────────────────────────
      // raw→display:  x_d = y_r,       y_d = W−1−x_r
      // inverse:      x_r = W−1−y_d,   y_r = x_d
      270 => Rect.fromLTRB(
          W - 1 - dy1, // raw left   = W−1 − display bottom
          dx0,          // raw top    = display left
          W - 1 - dy0, // raw right  = W−1 − display top
          dx1,          // raw bottom = display right
        ),

      // ── 90° CW rotation ─────────────────────────────────────────────
      // raw→display:  x_d = H−1−y_r,  y_d = x_r
      // inverse:      x_r = y_d,       y_r = H−1−x_d
      90 => Rect.fromLTRB(
          dy0,          // raw left   = display top
          H - 1 - dx1, // raw top    = H−1 − display right
          dy1,          // raw right  = display bottom
          H - 1 - dx0, // raw bottom = H−1 − display left
        ),

      // ── 180° rotation ────────────────────────────────────────────────
      // raw→display:  x_d = W−1−x_r,  y_d = H−1−y_r
      // inverse:      x_r = W−1−x_d,  y_r = H−1−y_d
      180 => Rect.fromLTRB(
          W - 1 - dx1,
          H - 1 - dy1,
          W - 1 - dx0,
          H - 1 - dy0,
        ),

      // ── 0° — no rotation, coordinates are already in raw space ───────
      _ => boundingBox,
    };

    // Clamp to valid raw frame bounds.
    return Rect.fromLTRB(
      raw.left.clamp(0, W - 1),
      raw.top.clamp(0, H - 1),
      raw.right.clamp(1, W),
      raw.bottom.clamp(1, H),
    );
  }
}
