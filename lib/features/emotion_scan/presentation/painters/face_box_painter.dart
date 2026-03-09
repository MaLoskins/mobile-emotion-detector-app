// File: lib/features/emotion_scan/presentation/painters/face_box_painter.dart
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../../core/theme.dart';
import '../../infrastructure/vision/face_detection_result.dart';

class FaceBoxPainter extends CustomPainter {
  const FaceBoxPainter({
    required this.faceResult,
    this.strokeWidth = 2.0,
  });

  final FaceDetectionResult faceResult;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect box = _transformRect(faceResult.boundingBox, size);
    _drawCorners(canvas, box);
  }

  Rect _transformRect(Rect raw, Size canvas) {
    final double x1 = _tx(raw.left, canvas);
    final double x2 = _tx(raw.right, canvas);
    final double y1 = _ty(raw.top, canvas);
    final double y2 = _ty(raw.bottom, canvas);

    final double left = math.min(x1, x2);
    final double right = math.max(x1, x2);
    final double top = math.min(y1, y2);
    final double bottom = math.max(y1, y2);

    return Rect.fromLTRB(left, top, right, bottom);
  }

  double _tx(double rawX, Size canvas) {
    final double imgW = faceResult.imageWidth.toDouble();
    final double imgH = faceResult.imageHeight.toDouble();

    final double mapped;
    final int rot = faceResult.sensorOrientation;

    if (rot == 90 || rot == 270) {
      mapped = rawX * canvas.width / imgH;
    } else {
      mapped = rawX * canvas.width / imgW;
    }

    return faceResult.isFrontCamera ? canvas.width - mapped : mapped;
  }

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

  void _drawCorners(Canvas canvas, Rect r) {
    final paint = Paint()
      ..color = AppTheme.accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final double len = r.shortestSide * 0.20;

    final List<List<Offset>> corners = [
      [Offset(r.left, r.top + len), Offset(r.left, r.top), Offset(r.left + len, r.top)],
      [Offset(r.right - len, r.top), Offset(r.right, r.top), Offset(r.right, r.top + len)],
      [Offset(r.right, r.bottom - len), Offset(r.right, r.bottom), Offset(r.right - len, r.bottom)],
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
  bool shouldRepaint(FaceBoxPainter old) => faceResult != old.faceResult;
}
