// File: lib/features/emotion_scan/presentation/widgets/camera_preview_view.dart
//
// REVISED for Samsung S25 Ultra (SM-S938B): sensor=270°, preview=720×480
//
// The camera plugin always reports previewSize in the *sensor's natural
// (landscape) orientation* — even when the device and preview are portrait.
// So previewSize = Size(720, 480) means:
//   • sensor landscape width  = 720  → becomes the portrait display HEIGHT
//   • sensor landscape height = 480  → becomes the portrait display WIDTH
//
// To get the correct portrait aspect ratio for the FittedBox we swap:
//   logical portrait width  = previewSize.height = 480
//   logical portrait height = previewSize.width  = 720
//
// This matches the CameraPreview widget's own sizing convention and
// ensures the CustomPaint overlay covers exactly the same pixel area.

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
