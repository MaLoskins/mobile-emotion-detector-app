// File: lib/features/emotion_scan/presentation/painters/face_box_painter.dart
//
// REVISED coordinate transform for Samsung S25 Ultra (SM-S938B)
// ─────────────────────────────────────────────────────────────
// Device specifics logged:
//   sensorOrientation = 270°
//   preview = 720 × 480  (landscape sensor, portrait display)
//
// ML Kit bounding boxes are returned in the **rotated image coordinate**
// space when the InputImageRotation is set correctly — i.e. the box is
// already in "display upright" coordinates after ML Kit applies the
// rotation internally. However the box values are still expressed in
// pixel units of the *original unrotated* image dimensions.
//
// Correct mapping for sensorOrientation=270, portrait display:
//   In the unrotated frame:  imageWidth=720 (landscape W), imageHeight=480 (landscape H)
//   After 270° CW rotation:  display W maps to imageHeight, display H maps to imageWidth
//   Front camera:            x is mirrored
//
// The painter must map from raw-image pixel coords → canvas coords using
// the rotated dimensions. The rule is:
//
//   sensorOrientation 90 or 270 → axes are swapped
//     canvas_x = box_x_raw * canvasWidth  / imageHeight  (then mirror for front)
//     canvas_y = box_y_raw * canvasHeight / imageWidth
//
//   sensorOrientation 0 or 180 → axes are straight
//     canvas_x = box_x_raw * canvasWidth  / imageWidth   (then mirror for front)
//     canvas_y = box_y_raw * canvasHeight / imageHeight
//
// Front camera mirror: x′ = canvasWidth − x
// (The camera plugin shows the front preview mirrored; ML Kit's input
//  rotation does NOT compensate for the mirror, so we must flip x.)

import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../infrastructure/vision/face_detection_result.dart';

class FaceBoxPainter extends CustomPainter {
  const FaceBoxPainter({
    required this.faceResult,
    this.color = Colors.cyanAccent,
    this.strokeWidth = 2.5,
  });

  final FaceDetectionResult faceResult;
  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect box = _transformRect(faceResult.boundingBox, size);
    _drawCorners(canvas, box);

    // Optional: paint raw debug rect (comment out for production).
    // _drawDebugRaw(canvas, faceResult.boundingBox, size);
  }

  Rect _transformRect(Rect raw, Size canvas) {
    final double x1 = _tx(raw.left, canvas);
    final double x2 = _tx(raw.right, canvas);
    final double y1 = _ty(raw.top, canvas);
    final double y2 = _ty(raw.bottom, canvas);

    // IMPORTANT: after mirroring (front camera) or other transforms,
    // left/right and top/bottom can swap. Normalize to avoid inverted rects.
    final double left = math.min(x1, x2);
    final double right = math.max(x1, x2);
    final double top = math.min(y1, y2);
    final double bottom = math.max(y1, y2);

    return Rect.fromLTRB(left, top, right, bottom);
  }

  // ── X mapping ───────────────────────────────────────────────────────────
  // For 90°/270° sensors the image is rotated 90°, so the raw X axis
  // of the image maps to the HEIGHT dimension of the display canvas.
  double _tx(double rawX, Size canvas) {
    final double imgW = faceResult.imageWidth.toDouble();
    final double imgH = faceResult.imageHeight.toDouble();

    final double mapped;
    final int rot = faceResult.sensorOrientation;

    if (rot == 90 || rot == 270) {
      // Swapped axes.
      mapped = rawX * canvas.width / imgH;
    } else {
      mapped = rawX * canvas.width / imgW;
    }

    // Front camera preview is mirrored horizontally.
    return faceResult.isFrontCamera ? canvas.width - mapped : mapped;
  }

  // ── Y mapping ───────────────────────────────────────────────────────────
  // Raw Y maps to the canvas HEIGHT direction.
  // For 90°/270° sensors, raw Y scales against imageWidth.
  double _ty(double rawY, Size canvas) {
    final double imgW = faceResult.imageWidth.toDouble();
    final double imgH = faceResult.imageHeight.toDouble();

    final int rot = faceResult.sensorOrientation;
    if (rot == 90 || rot == 270) {
      return rawY * canvas.height / imgW;
    } else {
      return rawY * canvas.height / imgH;
    }
  }

  // ── Corner-bracket drawing ──────────────────────────────────────────────
  void _drawCorners(Canvas canvas, Rect r) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final double len = r.shortestSide * 0.20;

    final List<List<Offset>> corners = [
      // top-left
      [Offset(r.left, r.top + len), Offset(r.left, r.top), Offset(r.left + len, r.top)],
      // top-right
      [Offset(r.right - len, r.top), Offset(r.right, r.top), Offset(r.right, r.top + len)],
      // bottom-right
      [Offset(r.right, r.bottom - len), Offset(r.right, r.bottom), Offset(r.right - len, r.bottom)],
      // bottom-left
      [Offset(r.left + len, r.bottom), Offset(r.left, r.bottom), Offset(r.left, r.bottom - len)],
    ];

    for (final pts in corners) {
      canvas.drawPath(
        Path()
          ..moveTo(pts[0].dx, pts[0].dy)
          ..lineTo(pts[1].dx, pts[1].dy)
          ..lineTo(pts[2].dx, pts[2].dy),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(FaceBoxPainter old) =>
      faceResult != old.faceResult || color != old.color;
}