// File: lib/features/emotion_scan/presentation/widgets/camera_preview_view.dart
//
// The camera plugin reports previewSize in the sensor's natural (landscape)
// orientation regardless of display orientation. For portrait display we
// swap width/height so the FittedBox aspect ratio matches the actual
// on-screen preview and the CustomPaint overlay aligns pixel-for-pixel.

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import '../../application/emotion_scan_state.dart';
import '../painters/face_box_painter.dart';

class CameraPreviewView extends StatelessWidget {
  const CameraPreviewView({
    super.key,
    required this.controller,
    required this.state,
  });

  final CameraController controller;
  final EmotionScanState state;

  @override
  Widget build(BuildContext context) {
    // previewSize is always reported in landscape (sensor native) orientation.
    final Size previewSize = controller.value.previewSize!;

    // Swap W↔H so our aspect ratio matches portrait display.
    final double logicalW = previewSize.height; // 480 for this device
    final double logicalH = previewSize.width;  // 720 for this device

    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          // ── Camera preview ────────────────────────────────────────────────
          FittedBox(
            fit: BoxFit.cover,
            child: SizedBox(
              width:  logicalW,
              height: logicalH,
              child:  CameraPreview(controller),
            ),
          ),
          // ── Face-box overlay ──────────────────────────────────────────────
          // CustomPaint fills the same StackFit.expand canvas, so its
          // coordinate space (0,0)→(screenW, screenH) matches the stretched
          // camera preview. FaceBoxPainter scales the ML Kit box coords
          // into this space using the raw image dimensions + rotation.
          if (state.faceResult != null)
            CustomPaint(
              painter: FaceBoxPainter(faceResult: state.faceResult!),
            ),
        ],
      ),
    );
  }
}
