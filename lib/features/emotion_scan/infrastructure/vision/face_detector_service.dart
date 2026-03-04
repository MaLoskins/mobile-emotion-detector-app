// File: lib/features/emotion_scan/infrastructure/vision/face_detector_service.dart
//
// CHANGES in this revision
// ────────────────────────
// • Now accepts CameraFrameBytes (pre-copied) instead of CameraFrame, so no
//   native buffer is held open across the async processImage() call.
// • NV21 conversion logic kept identical (still the correct fix for the
//   InputImageConverterError); just operates on PlaneBytes instead of Plane.

import 'dart:typed_data';
import 'dart:ui';
import 'package:camera/camera.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import '../../../../core/logger.dart';
import '../../../../core/result.dart';
import '../camera/camera_frame_bytes.dart';
import 'face_detection_result.dart';

class FaceDetectorService {
  FaceDetectorService() : _log = const AppLogger('FaceDetectorService') {
    _detector = FaceDetector(
      options: FaceDetectorOptions(
        performanceMode:      FaceDetectorMode.fast,
        enableLandmarks:      false,
        enableClassification: false,
        enableTracking:       false,
        minFaceSize:          0.15,
      ),
    );
  }

  final AppLogger         _log;
  late final FaceDetector _detector;

  // ── Public API ─────────────────────────────────────────────────────────

  /// Accepts pre-copied [CameraFrameBytes] — safe to use across async calls.
  Future<Result<FaceDetectionResult?>> detectFromBytes(
      CameraFrameBytes frame) async {
    try {
      final inputImage = _buildInputImage(frame);
      final faces      = await _detector.processImage(inputImage);

      if (faces.isEmpty) return const Ok(null);

      final face = faces.reduce((a, b) =>
          _area(a.boundingBox) > _area(b.boundingBox) ? a : b);

      final imgW = frame.width;
      final imgH = frame.height;

      final box = Rect.fromLTRB(
        face.boundingBox.left.clamp(0.0,   imgW.toDouble()),
        face.boundingBox.top.clamp(0.0,    imgH.toDouble()),
        face.boundingBox.right.clamp(0.0,  imgW.toDouble()),
        face.boundingBox.bottom.clamp(0.0, imgH.toDouble()),
      );

      return Ok(FaceDetectionResult(
        boundingBox:       box,
        imageWidth:        imgW,
        imageHeight:       imgH,
        sensorOrientation: frame.sensorOrientation,
        isFrontCamera:     frame.isFrontCamera,
      ));
    } catch (e, st) {
      _log.e('detect() failed', e, st);
      return Err('Face detection error: $e', e, st);
    }
  }

  Future<void> dispose() async => _detector.close();

  // ── InputImage construction ─────────────────────────────────────────────

  InputImage _buildInputImage(CameraFrameBytes frame) {
    final rotation = _sensorToInputRotation(frame.sensorOrientation);

    switch (frame.formatGroup) {
      case ImageFormatGroup.yuv420:
        // Build NV21: compact, stride-free, exactly what ML Kit expects.
        // See detailed comment in the NV21 converter below.
        final nv21 = _yuv420ToNv21(frame);
        return InputImage.fromBytes(
          bytes:    nv21,
          metadata: InputImageMetadata(
            size:        Size(frame.width.toDouble(), frame.height.toDouble()),
            rotation:    rotation,
            format:      InputImageFormat.nv21,
            // NV21 Y-plane has no row padding — stride == width.
            bytesPerRow: frame.width,
          ),
        );

      case ImageFormatGroup.bgra8888:
        return InputImage.fromBytes(
          bytes:    frame.planes[0].bytes,
          metadata: InputImageMetadata(
            size:        Size(frame.width.toDouble(), frame.height.toDouble()),
            rotation:    rotation,
            format:      InputImageFormat.bgra8888,
            bytesPerRow: frame.planes[0].bytesPerRow,
          ),
        );

      default:
        throw UnsupportedError(
            'FaceDetectorService: unsupported format ${frame.formatGroup}');
    }
  }

  // ── YUV_420_888 → NV21 ─────────────────────────────────────────────────
  //
  // NV21 layout:
  //   [Y₀₀ … Y_wh]              full-res luma, no padding
  //   [V₀₀ U₀₀ V₀₁ U₀₁ …]      half-res chroma, interleaved V then U
  //
  // We strip row-stride padding from Y and handle the chroma pixel-stride
  // (1 = I420 planar, 2 = NV12/NV21 semi-planar) by sampling via
  // bytesPerPixel from the PlaneBytes copy.
  static Uint8List _yuv420ToNv21(CameraFrameBytes frame) {
    final int w = frame.width;
    final int h = frame.height;

    final Uint8List nv21 = Uint8List(w * h + (w ~/ 2) * (h ~/ 2) * 2);
    int outIdx = 0;

    // ── Y plane ──────────────────────────────────────────────────────────
    final yBytes     = frame.planes[0].bytes;
    final yRowStride = frame.planes[0].bytesPerRow;
    for (int row = 0; row < h; row++) {
      final int rowStart = row * yRowStride;
      for (int col = 0; col < w; col++) {
        nv21[outIdx++] = yBytes[rowStart + col];
      }
    }

    // ── VU chroma (interleaved, half resolution) ──────────────────────────
    final uBytes      = frame.planes[1].bytes;
    final vBytes      = frame.planes[2].bytes;
    final uvRowStride = frame.planes[1].bytesPerRow;
    final uvPixStride = frame.planes[1].bytesPerPixel; // already defaults to 1

    for (int row = 0; row < h ~/ 2; row++) {
      for (int col = 0; col < w ~/ 2; col++) {
        final int src = row * uvRowStride + col * uvPixStride;
        nv21[outIdx++] = vBytes[src]; // V first → NV21
        nv21[outIdx++] = uBytes[src]; // U second → NV21
      }
    }

    return nv21;
  }

  InputImageRotation _sensorToInputRotation(int degrees) =>
      switch (degrees) {
        0   => InputImageRotation.rotation0deg,
        90  => InputImageRotation.rotation90deg,
        180 => InputImageRotation.rotation180deg,
        270 => InputImageRotation.rotation270deg,
        _   => InputImageRotation.rotation0deg,
      };

  double _area(dynamic r) => r.width * r.height;
}
