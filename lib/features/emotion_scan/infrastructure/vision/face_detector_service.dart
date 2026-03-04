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
/// Coordinate note
/// ───────────────
/// ML Kit returns bounding boxes in the **input image coordinate space**
/// (before rotation). We store those raw pixel coords together with the
/// sensor orientation so the overlay painter can apply the correct
/// canvas transformation at draw time.
class FaceDetectorService {
  FaceDetectorService() : _log = const AppLogger('FaceDetectorService') {
    _detector = FaceDetector(
      options: FaceDetectorOptions(
        // FAST mode is critical for real-time streaming at 12 fps.
        performanceMode: FaceDetectorMode.fast,
        enableLandmarks:     false,
        enableClassification: false,
        enableTracking:       false,
        minFaceSize:          0.15, // ignore tiny faces far from camera
      ),
    );
  }

  final AppLogger _log;
  late final FaceDetector _detector;

  // ── Public API ───────────────────────────────────────────────────────────

  /// Returns the largest face found in [frame], or null if none detected.
  Future<Result<FaceDetectionResult?>> detect(CameraFrame frame) async {
    try {
      final inputImage = _buildInputImage(frame);
      final faces      = await _detector.processImage(inputImage);

      if (faces.isEmpty) return const Ok(null);

      // Keep the largest face (by bounding-box area).
      final face = faces.reduce((a, b) =>
          _area(a.boundingBox) > _area(b.boundingBox) ? a : b);

      final imgW = frame.image.width;
      final imgH = frame.image.height;

      final box = Rect.fromLTRB(
        face.boundingBox.left.clamp(0.0, imgW.toDouble()),
        face.boundingBox.top.clamp(0.0, imgH.toDouble()),
        face.boundingBox.right.clamp(0.0, imgW.toDouble()),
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

  Future<void> dispose() async {
    await _detector.close();
  }

  // ── Helpers ──────────────────────────────────────────────────────────────

  InputImage _buildInputImage(CameraFrame frame) {
    final CameraImage img = frame.image;

    // ── Format mapping ─────────────────────────────────────────────────
    // Android: ImageFormatGroup.yuv420  → InputImageFormat.yuv_420_888
    // iOS:     ImageFormatGroup.bgra8888 → InputImageFormat.bgra8888
    final format   = _toInputImageFormat(img.format.group);
    final rotation = _sensorToInputRotation(frame.sensorOrientation);

    // ── Byte assembly ──────────────────────────────────────────────────
    // For YUV420 (Android) concatenate all three planes (Y, U, V).
    // For BGRA8888 (iOS) there is exactly one plane.
    final bytes = _gatherBytes(img);

    return InputImage.fromBytes(
      bytes: bytes,
      metadata: InputImageMetadata(
        size:        Size(img.width.toDouble(), img.height.toDouble()),
        rotation:    rotation,
        format:      format,
        bytesPerRow: img.planes[0].bytesPerRow,
      ),
    );
  }

  /// Concatenate all CameraImage planes into one contiguous buffer.
  /// For BGRA8888 this is a zero-copy return of planes[0].bytes.
  Uint8List _gatherBytes(CameraImage img) {
    if (img.planes.length == 1) return img.planes[0].bytes;

    final total = img.planes.fold<int>(0, (s, p) => s + p.bytes.length);
    final out   = Uint8List(total);
    int offset  = 0;
    for (final plane in img.planes) {
      out.setRange(offset, offset + plane.bytes.length, plane.bytes);
      offset += plane.bytes.length;
    }
    return out;
  }

  InputImageFormat _toInputImageFormat(ImageFormatGroup group) =>
      switch (group) {
        ImageFormatGroup.yuv420   => InputImageFormat.yuv_420_888,
        ImageFormatGroup.bgra8888 => InputImageFormat.bgra8888,
        _                         => InputImageFormat.yuv_420_888,
      };

  /// Maps integer sensor degrees to the ML Kit rotation enum.
  InputImageRotation _sensorToInputRotation(int degrees) =>
      switch (degrees) {
        0   => InputImageRotation.rotation0deg,
        90  => InputImageRotation.rotation90deg,
        180 => InputImageRotation.rotation180deg,
        270 => InputImageRotation.rotation270deg,
        _   => InputImageRotation.rotation0deg,
      };

  double _area(dynamic r) {
    // r is dart:ui Rect or google Rect — both have width/height getters.
    return r.width * r.height;
  }
}
