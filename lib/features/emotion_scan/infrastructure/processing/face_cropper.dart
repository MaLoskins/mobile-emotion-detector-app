// File: lib/features/emotion_scan/infrastructure/processing/face_cropper.dart
//
// FIX: rotate cropped face patch to upright before inference
// ──────────────────────────────────────────────────────────
// The raw camera frame arriving from the sensor is in landscape orientation
// (720×480 for this device). The sensor is mounted rotated 270° CW relative
// to the display. This means that in the raw frame, the face is lying on its
// side (rotated 270° CW from upright, i.e. rotated 90° CCW from upright).
//
// We crop from the raw frame using raw-sensor bounding box coordinates
// (correct, as established in previous fixes). But the resulting 128×128
// patch contains a sideways face. The emotion model was trained on upright
// FER2013 images. Feeding it a sideways face produces a stable, wrong
// distribution regardless of actual expression.
//
// Fix: after bilinear resize to [inputSize × inputSize], rotate the patch
// to compensate for the sensor orientation before writing to the float tensor.
//
// Rotation applied per sensorOrientation:
//   270° sensor → rotate patch 90° CCW  (= 270° CW)
//    90° sensor → rotate patch 90° CW   (= 270° CCW)
//   180° sensor → rotate patch 180°
//     0° sensor → no rotation
//
// Front-camera mirror: after rotation, mirror horizontally.
// (The model is trained on de-mirrored FER2013 data, but face expressions
//  are largely symmetric so mirroring has negligible effect in practice.
//  We include it for correctness.)

import 'dart:typed_data';
import '../../../../core/constants.dart';
import '../vision/face_detection_result.dart';
import 'dart:ui' show Rect;

class FaceCropper {
  const FaceCropper._();

  static final int _S = AppConstants.modelInputSize; // 128

  /// Crop the face region from [rgbBytes] (raw sensor frame, row-major RGB),
  /// resize to [_S × _S], rotate to upright for the model, convert to
  /// grayscale if [inputChannels == 1], and normalise to [0.0, 1.0].
  ///
  /// [rawFace] must be in RAW SENSOR coordinate space (not display space).
  static Float32List cropAndResize(
    Uint8List             rgbBytes,
    int                   frameWidth,
    int                   frameHeight,
    FaceDetectionResult   rawFace,
  ) {
    final Rect  box = rawFace.boundingBox;
    final int   C   = AppConstants.inputChannels; // 1 (grayscale)

    // ── Step 1: Bilinear crop + resize to S×S ────────────────────────────
    // Output: pixel buffer [S][S][3] stored as flat Uint8List, row-major RGB.
    final Uint8List cropped = Uint8List(_S * _S * 3);

    final double srcW = (box.right  - box.left).clamp(1.0, frameWidth.toDouble());
    final double srcH = (box.bottom - box.top ).clamp(1.0, frameHeight.toDouble());

    for (int dy = 0; dy < _S; dy++) {
      for (int dx = 0; dx < _S; dx++) {
        // Map output pixel (dx, dy) → source pixel (sx, sy).
        final double srcX = box.left + (dx + 0.5) / _S * srcW - 0.5;
        final double srcY = box.top  + (dy + 0.5) / _S * srcH - 0.5;

        // Bilinear interpolation.
        final int x0 = srcX.floor().clamp(0, frameWidth  - 1);
        final int y0 = srcY.floor().clamp(0, frameHeight - 1);
        final int x1 = (x0 + 1).clamp(0, frameWidth  - 1);
        final int y1 = (y0 + 1).clamp(0, frameHeight - 1);

        final double fx = srcX - x0;
        final double fy = srcY - y0;

        final int i00 = (y0 * frameWidth + x0) * 3;
        final int i10 = (y0 * frameWidth + x1) * 3;
        final int i01 = (y1 * frameWidth + x0) * 3;
        final int i11 = (y1 * frameWidth + x1) * 3;

        final int dstIdx = (dy * _S + dx) * 3;

        for (int c = 0; c < 3; c++) {
          final double v =
              (1 - fx) * (1 - fy) * rgbBytes[i00 + c] +
              fx       * (1 - fy) * rgbBytes[i10 + c] +
              (1 - fx) * fy       * rgbBytes[i01 + c] +
              fx       * fy       * rgbBytes[i11 + c];
          cropped[dstIdx + c] = v.round().clamp(0, 255);
        }
      }
    }

    // ── Step 2: Rotate patch to upright orientation ───────────────────────
    //
    // The crop is taken from the raw sensor frame where the face is rotated
    // by sensorOrientation degrees CW. To get an upright face we apply the
    // inverse rotation to the patch.
    //
    // Convention: _rotatePatch(src, turns) where turns = quarter-turns CW.
    //   sensorOrientation 270 → need 1 quarter-turn CCW = 3 quarter-turns CW
    //   sensorOrientation  90 → need 1 quarter-turn CW  = 1 quarter-turn CW
    //   sensorOrientation 180 → need 2 quarter-turns CW = 2 quarter-turns CW
    //   sensorOrientation   0 → no rotation             = 0 quarter-turns CW
    final Uint8List rotated = _rotatePatch(
      cropped,
      switch (rawFace.sensorOrientation) {
        270 => 3, // 3 × 90° CW = 270° CW = 90° CCW
        90  => 1,
        180 => 2,
        _   => 0,
      },
    );

    // ── Step 3: Mirror for front camera ──────────────────────────────────
    final Uint8List oriented = rawFace.isFrontCamera
        ? _mirrorHorizontal(rotated)
        : rotated;

    // ── Step 4: Convert to grayscale / normalise → Float32List ──────────
    final Float32List tensor = Float32List(_S * _S * C);

    for (int row = 0; row < _S; row++) {
      for (int col = 0; col < _S; col++) {
        final int srcIdx = (row * _S + col) * 3;
        final double r = oriented[srcIdx    ].toDouble();
        final double g = oriented[srcIdx + 1].toDouble();
        final double b = oriented[srcIdx + 2].toDouble();

        if (C == 1) {
          // BT.601 luma — same formula the model's training pipeline used.
          final double y = 0.299 * r + 0.587 * g + 0.114 * b;
          tensor[row * _S + col] = y / 255.0;
        } else {
          final int dstBase = (row * _S + col) * 3;
          tensor[dstBase    ] = r / 255.0;
          tensor[dstBase + 1] = g / 255.0;
          tensor[dstBase + 2] = b / 255.0;
        }
      }
    }

    return tensor;
  }

  // ── Rotation helpers ────────────────────────────────────────────────────

  /// Rotate a flat RGB [S×S×3] buffer by [turns] quarter-turns clockwise.
  static Uint8List _rotatePatch(Uint8List src, int turns) {
    turns = turns % 4;
    if (turns == 0) return src;

    final Uint8List dst = Uint8List(_S * _S * 3);
    for (int row = 0; row < _S; row++) {
      for (int col = 0; col < _S; col++) {
        // Map destination (row,col) → source (sr,sc) for CW rotation.
        final int sr, sc;
        switch (turns) {
          case 1: // 90° CW:  dst(r,c) ← src(S-1-c, r)
            sr = _S - 1 - col; sc = row;
          case 2: // 180°:    dst(r,c) ← src(S-1-r, S-1-c)
            sr = _S - 1 - row; sc = _S - 1 - col;
          case 3: // 270° CW = 90° CCW: dst(r,c) ← src(c, S-1-r)
            sr = col; sc = _S - 1 - row;
          default:
            sr = row; sc = col;
        }
        final int dstIdx = (row * _S + col) * 3;
        final int srcIdx = (sr  * _S + sc ) * 3;
        dst[dstIdx    ] = src[srcIdx    ];
        dst[dstIdx + 1] = src[srcIdx + 1];
        dst[dstIdx + 2] = src[srcIdx + 2];
      }
    }
    return dst;
  }

  /// Mirror a flat RGB [S×S×3] buffer horizontally.
  static Uint8List _mirrorHorizontal(Uint8List src) {
    final Uint8List dst = Uint8List(_S * _S * 3);
    for (int row = 0; row < _S; row++) {
      for (int col = 0; col < _S; col++) {
        final int dstIdx = (row * _S + col) * 3;
        final int srcIdx = (row * _S + (_S - 1 - col)) * 3;
        dst[dstIdx    ] = src[srcIdx    ];
        dst[dstIdx + 1] = src[srcIdx + 1];
        dst[dstIdx + 2] = src[srcIdx + 2];
      }
    }
    return dst;
  }
}