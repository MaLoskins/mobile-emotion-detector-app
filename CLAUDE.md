# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

**Emotion Scanner** — a real-time on-device facial emotion detection Flutter app. Captures camera frames, detects faces via ML Kit, crops/resizes face regions, runs TFLite inference to classify emotions, and displays results with EMA smoothing. Runs entirely offline with no cloud calls.

## Build & Run Commands

```bash
flutter pub get          # Install dependencies
flutter run              # Run on connected device (Android/iOS/Windows)
flutter analyze          # Static analysis (uses flutter_lints)
flutter test             # Run all tests
flutter test test/core/utils/ema_smoother_test.dart  # Run a single test file
```

## Architecture

The app follows a **feature-based layered architecture** under `lib/features/emotion_scan/`:

- **domain/** — `EmotionPrediction` value object (model-agnostic: labels are loaded from `labels.txt` at runtime, no hardcoded enum)
- **application/** — `EmotionScanController` (ChangeNotifier) owns the entire pipeline lifecycle; `EmotionScanState` is an immutable state snapshot
- **infrastructure/** — Platform services:
  - `camera/` — `CameraService` wraps the `camera` package; `CameraFrame`/`CameraFrameBytes` handle frame data
  - `vision/` — `FaceDetectorService` wraps `google_mlkit_face_detection`; `FaceDetectionResult` carries bounding box + metadata
  - `ml/` — `EmotionModelService` runs TFLite inference via low-level tensor API (`setTo`/`invoke`/`data`); `ModelConfig` documents expected I/O
  - `processing/` — `FrameProcessor` orchestrates the 6-stage pipeline (detect → coord transform → convert → crop → infer → smooth); `ImageConverter`, `FaceCropper`, `ImageResizer` handle pixel manipulation
- **presentation/** — `EmotionScanScreen` (StatefulWidget with lifecycle observer), plus widgets: `CameraPreviewView`, `EmotionHud`, `DebugPanel`, `ControlsBar`, `FaceBoxPainter`

Shared utilities live in `lib/core/`: `Result<T>` (sealed Ok/Err type), `AppConstants` (all tuneable knobs), `AppTheme` (dark-pastel design system with dynamic label colours by index), `AppLogger`, `EmaSmoother`, `RateLimiter`, `MathUtils`.

## UI Design

- **Dark pastel palette** defined in `lib/core/theme.dart` — deep charcoal base, muted accent colours
- **Fixed camera card** at top (never scrolls), scrollable content area below for emotion HUD, debug panel, and future feature modules
- **EmotionHud** is collapsed by default (top label + confidence), tap to expand and show full probability distribution
- **Label colours** are assigned dynamically by index from a rotating palette — no hardcoded per-emotion colours
- **No emojis** anywhere in the UI

## Key Pipeline Details

The frame processing pipeline in `FrameProcessor` runs 6 stages per frame:
1. Face detection (ML Kit, returns bounding box in **display** coordinate space)
2. Coordinate transform — converts display-space box to **raw sensor-space** box (critical: ML Kit outputs rotated coords, but the RGB buffer is unrotated)
3. YUV→RGB conversion
4. Face crop + resize to model input size
5. TFLite inference
6. EMA probability smoothing (optional, configurable alpha)

## Model Configuration

All model parameters are centralized in `lib/core/constants.dart` (`AppConstants`). To swap the TFLite model, update these constants — the rest of the pipeline reads them automatically:
- `modelInputSize` (currently 48), `inputChannels` (1 = grayscale), `numClasses` (8)
- Model assets: `assets/models/emotion.tflite` and `assets/models/labels.txt`
- Current model: FER-Plus variant (vicksam/fer-model), outputs raw logits (softmax applied in code)

## Error Handling Pattern

The codebase uses a custom `Result<T>` sealed class (`lib/core/result.dart`) instead of exceptions for fallible operations. All infrastructure services return `Result<T>`. Members `isOk`, `isErr`, `unwrap`, `errMessage` are defined directly on the sealed class (not via extensions) to avoid Dart's extension resolution issues with `Result<void>`.

## Important Caveats

- The TFLite inference uses the low-level `tensor.setTo()` / `interpreter.invoke()` / `tensor.data` path — higher-level APIs like `interpreter.run()` silently fail or trigger shape mismatches with `tflite_flutter ^0.12.0`
- Face bounding boxes must be coordinate-transformed from display space to raw sensor space before cropping — without this, the model receives wrong image regions
- App lifecycle: only stop the camera pipeline on `paused` (not `inactive`) to avoid continuous restart churn from system UI overlays on Android
- The app is locked to portrait orientation to keep camera preview and face-box coordinates consistent
