// File: lib/features/emotion_scan/infrastructure/vision/face_detector_service.dart
import 'dart:typed_data';
import 'dart:ui';
import 'package:camera/camera.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import '../../../../core/logger.dart';
import '../../../../core/result.dart';
import '../camera/camera_frame.dart';
import 'face_detection_result.dart';

/// Wraps ML Kit [FaceDetector] with correct format and rotation handling.
///
/// Why NV21?
/// ─────────
/// The `camera` plugin on Android delivers YUV_420_888 frames as three
/// separate planes (Y, U, V) each with their own row-stride and pixel-stride
/// metadata. Passing the raw concatenated plane bytes to
/// `InputImage.fromBytes` with `yuv_420_888` metadata causes an
/// `IllegalArgumentException` (InputImageConverterError) because the buffer
/// length — which includes stride padding — doesn't match what ML Kit
/// calculates from (width × height × channels).
///
/// NV21 is a compact, stride-free layout:
///   • Y  plane: width × height bytes, one byte per pixel
///   • VU plane: (width/2) × (height/2) × 2 bytes, interleaved V then U
///   Total: width × height × 3/2 bytes — exactly what ML Kit expects.
///
/// Most Samsung (and other Android) camera sensors produce NV12/NV21
/// internally anyway; the conversion is a simple copy + interleave step
/// that avoids every stride-mismatch issue.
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

  final AppLogger    _log;
  late final FaceDetector _detector;

  // ── Public API ───────────────────────────────────────────────────────────

  Future<Result<FaceDetectionResult?>> detect(CameraFrame frame) async {
    try {
      final inputImage = _buildInputImage(frame);
      final faces      = await _detector.processImage(inputImage);

      if (faces.isEmpty) return const Ok(null);

      final face = faces.reduce((a, b) =>
          _area(a.boundingBox) > _area(b.boundingBox) ? a : b);

      final imgW = frame.image.width;
      final imgH = frame.image.height;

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

  // ── InputImage construction ───────────────────────────────────────────────

  InputImage _buildInputImage(CameraFrame frame) {
    final CameraImage img      = frame.image;
    final rotation             = _sensorToInputRotation(frame.sensorOrientation);

    switch (img.format.group) {
      case ImageFormatGroup.yuv420:
        // Android: convert YUV_420_888 → NV21 (compact, stride-free).
        // Pass as nv21 with bytesPerRow = width (no padding in NV21).
        final nv21 = _yuv420ToNv21(img);
        return InputImage.fromBytes(
          bytes:    nv21,
          metadata: InputImageMetadata(
            size:        Size(img.width.toDouble(), img.height.toDouble()),
            rotation:    rotation,
            format:      InputImageFormat.nv21,
            bytesPerRow: img.width, // NV21 Y-plane is always tightly packed
          ),
        );

      case ImageFormatGroup.bgra8888:
        // iOS: single plane, no conversion needed.
        return InputImage.fromBytes(
          bytes:    img.planes[0].bytes,
          metadata: InputImageMetadata(
            size:        Size(img.width.toDouble(), img.height.toDouble()),
            rotation:    rotation,
            format:      InputImageFormat.bgra8888,
            bytesPerRow: img.planes[0].bytesPerRow,
          ),
        );

      default:
        throw UnsupportedError(
            'FaceDetectorService: unsupported format ${img.format.group}');
    }
  }

  // ── YUV_420_888 → NV21 conversion ────────────────────────────────────────
  //
  // NV21 memory layout:
  //   [Y₀₀ Y₀₁ … Y₀ₙ]  ← full-resolution luma, row-major, 1 byte/pixel
  //   [V₀₀ U₀₀ V₀₁ U₀₁ …] ← half-resolution chroma, interleaved V then U
  //
  // We copy each source plane row-by-row to strip any row-stride padding,
  // then interleave V and U chroma bytes using their own pixel-stride
  // (1 for I420, 2 for NV12/NV21 semi-planar layouts).
  static Uint8List _yuv420ToNv21(CameraImage img) {
    final int w = img.width;
    final int h = img.height;

    // Exactly (w * h) + (w * h / 2) bytes — no padding.
    final Uint8List nv21 = Uint8List(w * h + (w ~/ 2) * (h ~/ 2) * 2);
    int outIdx = 0;

    // ── Y plane (full resolution) ─────────────────────────────────────────
    final Uint8List yBytes      = img.planes[0].bytes;
    final int       yRowStride  = img.planes[0].bytesPerRow;
    for (int row = 0; row < h; row++) {
      final int rowStart = row * yRowStride;
      for (int col = 0; col < w; col++) {
        nv21[outIdx++] = yBytes[rowStart + col];
      }
    }

    // ── VU chroma plane (half resolution, interleaved V then U = NV21) ────
    final Uint8List uBytes      = img.planes[1].bytes; // Cb (U)
    final Uint8List vBytes      = img.planes[2].bytes; // Cr (V)
    final int       uvRowStride = img.planes[1].bytesPerRow;
    // bytesPerPixel: 1 = fully-planar I420, 2 = semi-planar NV12/NV21.
    final int       uvPixStride = img.planes[1].bytesPerPixel ?? 1;

    for (int row = 0; row < h ~/ 2; row++) {
      for (int col = 0; col < w ~/ 2; col++) {
        final int src = row * uvRowStride + col * uvPixStride;
        nv21[outIdx++] = vBytes[src]; // V first  → NV21
        nv21[outIdx++] = uBytes[src]; // U second → NV21
      }
    }

    return nv21;
  }

  // ── Helpers ──────────────────────────────────────────────────────────────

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
