// File: lib/features/emotion_scan/presentation/painters/face_box_painter.dart
import 'package:flutter/material.dart';
import '../../infrastructure/vision/face_detection_result.dart';

/// Draws a corner-style bounding box around the detected face.
///
/// Coordinate transformation
/// ──────────────────────────
/// [FaceDetectionResult.boundingBox] is in raw image pixel coordinates
/// (pre-rotation). This painter applies the same transformation that the
/// camera plugin uses to display the preview.
///
///   Rotation 0° / 180°  → scale x by canvasW/imgW, y by canvasH/imgH
///   Rotation 90° / 270° → imgW maps to canvas height axis,
///                          imgH maps to canvas width axis.
///   Front camera          → mirror x: x′ = canvasW − x
class FaceBoxPainter extends CustomPainter {
  const FaceBoxPainter({
    required this.faceResult,
    this.color       = Colors.cyanAccent,
    this.strokeWidth = 2.5,
  });

  final FaceDetectionResult faceResult;
  final Color               color;
  final double              strokeWidth;

  @override
  void paint(Canvas canvas, Size canvasSize) {
    final Rect box = _transformRect(faceResult.boundingBox, canvasSize);
    _drawCorners(canvas, box);
  }

  Rect _transformRect(Rect raw, Size canvas) => Rect.fromLTRB(
        _tx(raw.left,   canvas),
        _ty(raw.top,    canvas),
        _tx(raw.right,  canvas),
        _ty(raw.bottom, canvas),
      );

  double _tx(double x, Size canvas) {
    final double imgW = faceResult.imageWidth.toDouble();
    final double imgH = faceResult.imageHeight.toDouble();
    double mapped;
    switch (faceResult.sensorOrientation) {
      case 90:
        mapped = x * canvas.width / imgH;
        break;
      case 270:
        mapped = canvas.width - x * canvas.width / imgH;
        break;
      default:
        mapped = x * canvas.width / imgW;
    }
    // Front-camera preview is horizontally mirrored — apply same flip.
    return faceResult.isFrontCamera ? canvas.width - mapped : mapped;
  }

  double _ty(double y, Size canvas) {
    final double imgW = faceResult.imageWidth.toDouble();
    final double imgH = faceResult.imageHeight.toDouble();
    return (faceResult.sensorOrientation == 90 ||
            faceResult.sensorOrientation == 270)
        ? y * canvas.height / imgW
        : y * canvas.height / imgH;
  }

  void _drawCorners(Canvas canvas, Rect r) {
    final paint = Paint()
      ..color       = color
      ..style       = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap   = StrokeCap.round;

    final double len = r.shortestSide * 0.18;

    final List<List<Offset>> corners = [
      [Offset(r.left,         r.top + len),    Offset(r.left,  r.top),    Offset(r.left  + len, r.top)],
      [Offset(r.right - len,  r.top),          Offset(r.right, r.top),    Offset(r.right, r.top  + len)],
      [Offset(r.right,        r.bottom - len), Offset(r.right, r.bottom), Offset(r.right - len, r.bottom)],
      [Offset(r.left  + len,  r.bottom),       Offset(r.left,  r.bottom), Offset(r.left, r.bottom - len)],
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
