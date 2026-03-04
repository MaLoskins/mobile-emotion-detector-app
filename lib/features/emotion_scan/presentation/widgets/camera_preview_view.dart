// File: lib/features/emotion_scan/presentation/widgets/camera_preview_view.dart
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import '../../application/emotion_scan_state.dart';
import '../painters/face_box_painter.dart';

/// Full-bleed camera preview with optional face-box overlay.
///
/// Sizing strategy: use [FittedBox] + [CameraPreview] dimensions trick to
/// fill the available space without distortion on any aspect ratio.
/// The camera plugin reports [previewSize] in landscape orientation even
/// on a portrait-locked device, so we swap W↔H when building the inner size.
class CameraPreviewView extends StatelessWidget {
  const CameraPreviewView({
    super.key,
    required this.controller,
    required this.state,
  });

  final CameraController   controller;
  final EmotionScanState   state;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return ClipRect(
          child: Stack(
            fit: StackFit.expand,
            children: [
              _preview(),
              if (state.faceResult != null)
                CustomPaint(
                  painter: FaceBoxPainter(faceResult: state.faceResult!),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _preview() {
    // CameraController.value.previewSize is always landscape (W > H).
    // In our portrait-locked app we swap to get the correct aspect ratio.
    final Size previewSize = controller.value.previewSize!;
    final double w = previewSize.height; // logical portrait width
    final double h = previewSize.width;  // logical portrait height

    return FittedBox(
      fit: BoxFit.cover,
      child: SizedBox(
        width:  w,
        height: h,
        child:  CameraPreview(controller),
      ),
    );
  }
}
