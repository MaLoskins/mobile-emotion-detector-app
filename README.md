# Emotion Scanner

Real-time on-device facial emotion detection for Flutter. Captures live camera frames, detects faces via Google ML Kit, classifies emotions through TFLite inference, and presents stabilised results with configurable EMA smoothing. The entire pipeline runs offline with zero cloud dependencies, making it suitable for privacy-sensitive and low-latency applications.

---

## Table of Contents

- [Requirements](#requirements)
- [Getting Started](#getting-started)
- [Application Architecture](#application-architecture)
  - [Layer Responsibilities](#layer-responsibilities)
- [ML Inference Pipeline](#ml-inference-pipeline)
  - [Data Flow](#data-flow)
  - [Pipeline Stages](#pipeline-stages)
  - [Throttling and Concurrency](#throttling-and-concurrency)
- [Coordinate Spaces](#coordinate-spaces)
- [Swapping Models](#swapping-models)
- [Configuration Reference](#configuration-reference)
- [UI Design](#ui-design)
- [Development](#development)
  - [Commands](#commands)
  - [Testing](#testing)
  - [Key Design Decisions](#key-design-decisions)
- [Project Structure](#project-structure)
- [License](#license)

---

## Requirements

| Requirement | Detail |
|---|---|
| Flutter SDK | `>=3.0.0 <4.0.0` |
| Dart SDK | `>=3.0.0` |
| Target platform | Android (camera + ML Kit + TFLite); iOS supported with platform-specific setup |
| Assets | `assets/models/emotion.tflite` and `assets/models/labels.txt` must be present before build |

### Dependencies

| Package | Version | Role |
|---|---|---|
| `camera` | `^0.10.5+9` | Camera live stream access |
| `google_mlkit_face_detection` | `^0.11.0` | On-device face detection |
| `tflite_flutter` | `^0.12.0` | On-device TFLite model inference |
| `flutter_lints` | `^3.0.0` | Static analysis rules |

---

## Getting Started

```bash
flutter pub get       # Install dependencies
flutter run           # Run on a connected device
flutter analyze       # Static analysis
flutter test          # Run all tests
```

Ensure the model assets are in place before building:

```
assets/
  models/
    emotion.tflite    # TFLite model binary
    labels.txt        # One class label per line, matching output tensor indices
```

---

## Application Architecture

The project uses a feature-based layered architecture. Shared utilities live in `lib/core/`, and the emotion detection feature is self-contained under `lib/features/emotion_scan/`.

```mermaid
graph TD
    subgraph core ["lib/core"]
        Constants["AppConstants"]
        Theme["AppTheme"]
        Result["Result&lt;T&gt;"]
        Utils["Utilities<br/>EmaSmoother, RateLimiter, MathUtils"]
    end

    subgraph feature ["lib/features/emotion_scan"]
        subgraph presentation ["Presentation"]
            Screen["EmotionScanScreen"]
            Widgets["CameraPreviewView<br/>EmotionHud, ControlsBar<br/>DebugPanel, FaceBoxPainter"]
        end

        subgraph application ["Application"]
            Controller["EmotionScanController"]
            State["EmotionScanState"]
        end

        subgraph infra ["Infrastructure"]
            Processor["FrameProcessor"]
            Services["CameraService<br/>FaceDetectorService<br/>EmotionModelService"]
            Processing["ImageConverter<br/>FaceCropper"]
        end

        subgraph domain ["Domain"]
            Prediction["EmotionPrediction"]
        end
    end

    Screen -->|listens to| Controller
    Screen --> Widgets
    Controller -->|emits| State
    Controller -->|delegates to| Processor
    Controller --> Services
    Processor --> Services
    Processor --> Processing
    Controller -->|produces| Prediction
    Constants -.->|configures| infra
```

### Layer Responsibilities

| Layer | Scope | Key Principle |
|---|---|---|
| **Domain** | `EmotionPrediction` -- pure value object carrying top label, confidence, full probability vector, and label list. | Model-agnostic. No hardcoded emotion types. Labels are strings loaded at runtime from `labels.txt`. |
| **Application** | `EmotionScanController` owns the full pipeline lifecycle (init, start, stop, dispose). Produces immutable `EmotionScanState` snapshots consumed by the UI. | Single source of truth. All state mutations flow through `_emit()` and `notifyListeners()`. |
| **Infrastructure** | Platform wrappers (camera, ML Kit, TFLite) and image processing utilities (YUV conversion, face cropping, bilinear resize, rotation). | Each service returns `Result<T>` for explicit error handling. No exceptions cross service boundaries. |
| **Presentation** | `EmotionScanScreen` (StatefulWidget with `WidgetsBindingObserver` for lifecycle) composes stateless widget components. | Zero business logic. All decisions made in the application and infrastructure layers. |

---

## ML Inference Pipeline

Each camera frame passes through a 6-stage pipeline orchestrated by `FrameProcessor`, designed for single-frame-in-flight execution with rate limiting.

```mermaid
flowchart LR
    Frame["Camera Frame"] --> Copy["Buffer Copy"]
    Copy --> FD["Face Detection"]
    FD -->|no face| Out["EmotionPrediction"]
    FD -->|face found| Coord["Coord Transform"]
    Coord --> RGB["YUV to RGB"]
    RGB --> Crop["Crop + Resize<br/>+ Rotate"]
    Crop --> Infer["TFLite Inference"]
    Infer --> Smooth["EMA Smoothing"]
    Smooth --> Out
```

### Data Flow

End-to-end message flow from camera hardware to rendered UI:

```mermaid
sequenceDiagram
    participant Cam as Camera
    participant Ctrl as Controller
    participant FP as FrameProcessor
    participant FD as FaceDetector
    participant ML as ModelService
    participant UI as Screen

    Cam->>Ctrl: YUV frame callback
    Ctrl->>FP: process(frame)
    Note over FP: Rate limit + busy check
    FP->>FP: Copy bytes to Dart heap
    FP->>FD: detectFromBytes()
    FD-->>FP: FaceDetectionResult

    alt No face detected
        FP-->>Ctrl: empty result
    else Face detected
        FP->>FP: toRawSensorCoords()
        FP->>FP: YUV to RGB, crop, resize, rotate
        FP->>ML: classify(tensor)
        ML-->>FP: probability vector
        FP->>FP: EMA smooth
        FP-->>Ctrl: FrameProcessorResult
    end

    Ctrl->>Ctrl: Hold-time gating
    Ctrl->>UI: notifyListeners()
```

### Pipeline Stages

| # | Stage | Component | Input | Output |
|---|---|---|---|---|
| 0 | Buffer copy | `CameraFrameBytes.copyFrom()` | Native camera buffer | Dart-heap byte copy (frees native buffer immediately) |
| 1 | Face detection | `FaceDetectorService` | NV21 bytes + rotation hint | `FaceDetectionResult` with bounding box in display space |
| 2 | Coord transform | `toRawSensorCoords()` | Display-space rect | Raw sensor-space rect (inverts rotation) |
| 3 | Colour conversion | `ImageConverter.toRgbFromBytes()` | YUV420 planes | Flat RGB `Uint8List` (BT.601) |
| 4 | Crop and prepare | `FaceCropper.cropAndResize()` | RGB buffer + raw rect | Normalised `Float32List` (bilinear resize, rotate upright, grayscale) |
| 5 | Inference | `EmotionModelService.classify()` | Float32List tensor | Probability vector (softmax applied if model outputs logits) |
| 6 | Smoothing | `EmaSmoother.update()` | Raw probabilities | Smoothed probabilities (configurable alpha, togglable) |

### Throttling and Concurrency

| Mechanism | Purpose | Configuration |
|---|---|---|
| `RateLimiter` | Caps inferences per second | `maxInferenceFps` (default: 12) |
| Busy flag | Drops frames arriving while previous frame is still processing | Internal to `FrameProcessor` |
| Hold timer | Minimum interval before displayed label can switch | `emotionHoldMs` (default: 400ms) |
| EMA smoothing | Stabilises probability distribution across frames | `defaultEmaAlpha` (default: 0.30) |

---

## Coordinate Spaces

The pipeline operates across two coordinate spaces. Mixing them causes the model to receive the wrong image region.

**Display space** -- ML Kit returns face bounding boxes in the rotated, portrait-oriented coordinate space (e.g. 480 x 720). This is used by `FaceBoxPainter` to render the overlay on the camera preview.

**Raw sensor space** -- The actual camera buffer is unrotated landscape (e.g. 720 x 480). `ImageConverter` and `FaceCropper` index into this buffer directly.

`FaceDetectionResult.toRawSensorCoords()` inverts the sensor rotation (0/90/180/270 degrees) to convert display-space bounding boxes into raw-space coordinates before cropping. The mathematical derivation for each rotation case is documented inline in `face_detection_result.dart`.

Front-camera mirroring is handled separately: the raw buffer is unmirrored, the preview widget applies a display mirror, and `FaceCropper` mirrors the cropped patch before inference.

---

## Swapping Models

The pipeline is model-agnostic. Class labels are loaded from `labels.txt` at runtime, and all tensor dimensions derive from `AppConstants`. To integrate a different TFLite model:

**Step 1** -- Update `lib/core/constants.dart`:

```dart
static const int modelInputSize = 128;  // model's expected square input dimension
static const int inputChannels  = 1;    // 1 = grayscale, 3 = RGB
static const int numClasses     = 10;   // must match line count in labels.txt
```

**Step 2** -- Replace the asset files:

```
assets/models/emotion.tflite    # new model binary
assets/models/labels.txt        # one label per line, order matching output indices
```

**Step 3** -- If the new model outputs post-softmax probabilities rather than raw logits, update `model_config.dart`:

```dart
static const bool outputIsProbability = true;
```

No other code changes required. The cropper, inference service, smoother, prediction type, and UI all adapt automatically.

---

## Configuration Reference

All tuneable pipeline parameters are centralised in `lib/core/constants.dart`:

| Constant | Type | Default | Purpose |
|---|---|---|---|
| `modelAssetPath` | `String` | `assets/models/emotion.tflite` | Path to the TFLite model asset |
| `labelsAssetPath` | `String` | `assets/models/labels.txt` | Path to the class labels file |
| `modelInputSize` | `int` | `48` | Square input dimension (height = width) |
| `inputChannels` | `int` | `1` | Number of input channels (1 = grayscale, 3 = RGB) |
| `numClasses` | `int` | `8` | Number of output classes; must match labels.txt line count |
| `maxInferenceFps` | `int` | `12` | Maximum inferences per second (rate limiter ceiling) |
| `defaultEmaAlpha` | `double` | `0.30` | EMA smoothing factor; 1.0 = no smoothing, lower = smoother |
| `emotionHoldMs` | `int` | `400` | Minimum interval (ms) before the displayed label can change |

`ModelConfig` in `model_config.dart` derives computed values (`flatInputLength`, `flatOutputLength`) from these constants and exposes `outputIsProbability` to control whether softmax is applied in code.

---

## UI Design

The interface uses a dark pastel design system defined in `lib/core/theme.dart`. The screen is divided into three zones:

- **Fixed top** -- Header with app title and live/idle status dot, followed by a 4:3 camera card with the face bounding box overlay. A thin divider separates this from the content below.
- **Scrollable middle** -- Emotion HUD (collapsed by default showing top label and confidence; tap to expand full distribution bars), optional debug panel (FPS, latency, throttle stats), and a placeholder slot for future feature modules.
- **Fixed bottom** -- Controls bar with play/stop button, smoothing toggle with alpha slider, and debug panel toggle.

| Design element | Detail |
|---|---|
| **Palette** | Dark pastel base. Background `#141420`, surfaces `#1C1C2E` / `#24243A`, borders `#2E2E48` |
| **Accent** | Subtle lavender (`#9B8EC4`) with a dimmed variant for inactive states |
| **Typography** | Light text (`#E0E0EC`) primary, muted tones (`#8888A4`, `#5C5C78`) secondary and tertiary |
| **Label colours** | Dynamically assigned by class index from a rotating 10-colour pastel palette |
| **Components** | Shared `AppTheme.card()` decoration for visual consistency across all cards |

---

## Development

### Commands

| Command | Purpose |
|---|---|
| `flutter pub get` | Install dependencies |
| `flutter run` | Run on connected device |
| `flutter analyze` | Static analysis with flutter_lints |
| `flutter test` | Run all unit tests |
| `flutter test <path>` | Run a single test file |

### Testing

| Test file | Coverage |
|---|---|
| `test/core/utils/ema_smoother_test.dart` | EMA convergence, reset behaviour, alpha=1.0 pass-through, unmodifiable output |
| `test/core/utils/rate_limiter_test.dart` | First-call allowance, throttle enforcement, reset, interval timing |

### Key Design Decisions

| Decision | Rationale |
|---|---|
| **`Result<T>` over exceptions** | Infrastructure services return a sealed `Ok`/`Err` type. Error paths are explicit at every call site. No unhandled exceptions from camera or model operations. |
| **Synchronous frame copy** | `CameraFrameBytes.copyFrom()` copies native buffer bytes to Dart heap before async work, releasing the native ImageReader buffer immediately and preventing buffer pool exhaustion. |
| **Low-level TFLite API** | Uses `tensor.setTo()` / `invoke()` / `tensor.data` instead of convenience wrappers to avoid shape inference and tensor reallocation issues with `tflite_flutter ^0.12.x`. |
| **EMA smoothing + hold timer** | Smoothing stabilises noisy per-frame predictions. The hold timer prevents label flickering when consecutive frames alternate between classes with similar confidence. |
| **Portrait orientation lock** | Ensures consistent coordinate mapping across camera sensor, ML Kit output, face overlay, and crop pipeline. Dynamic rotation would require re-deriving all transforms at runtime. |
| **Model-agnostic labels** | Class names loaded from `labels.txt` as plain strings at runtime. No hardcoded enum. The UI, smoother, and prediction types operate on index-based lists, enabling model replacement without code changes. |
| **Lifecycle-aware pipeline** | Pipeline stops only on `paused` (app backgrounded), not `inactive` (system UI overlays), avoiding stop/start churn from notification shade, permission dialogs, etc. |

---

## Project Structure

```
lib/
  main.dart                            Entry point; portrait orientation lock
  app.dart                             MaterialApp with AppTheme

  core/
    constants.dart                     All tuneable pipeline parameters
    theme.dart                         Dark pastel design system + dynamic label palette
    result.dart                        Sealed Result<T> type (Ok / Err)
    logger.dart                        Tagged debug logger
    utils/
      ema_smoother.dart                Exponential moving average for probability vectors
      rate_limiter.dart                Token-bucket FPS throttle
      math_utils.dart                  Softmax and numerical utilities
      stopwatch_utils.dart             High-resolution timing helper

  features/
    emotion_scan/
      domain/
        emotion_prediction.dart        Model-agnostic prediction value object

      application/
        emotion_scan_controller.dart   Pipeline lifecycle manager (ChangeNotifier)
        emotion_scan_state.dart        Immutable UI state snapshot with copyWith

      infrastructure/
        camera/
          camera_service.dart          Camera initialisation, stream start/stop
          camera_frame.dart            Raw frame wrapper (sensor metadata)
          camera_frame_bytes.dart      Dart-heap copy of frame data
        vision/
          face_detector_service.dart   ML Kit face detection, YUV-to-NV21 conversion
          face_detection_result.dart   Bounding box + coordinate space transforms
        ml/
          emotion_model_service.dart   TFLite model loading and inference
          model_config.dart            Derived tensor dimensions from AppConstants
        processing/
          frame_processor.dart         6-stage pipeline orchestrator
          image_converter.dart         YUV420 to RGB pixel conversion
          face_cropper.dart            Bilinear crop, resize, rotate, normalise

      presentation/
        emotion_scan_screen.dart       Main screen, lifecycle observer, layout
        painters/
          face_box_painter.dart        Corner-bracket face bounding box overlay
        widgets/
          camera_preview_view.dart     Camera preview card with face overlay
          emotion_hud.dart             Collapsible emotion label + distribution bars
          controls_bar.dart            Start/stop, smoothing, debug toggle controls
          debug_panel.dart             Real-time performance diagnostics

test/
  core/utils/
    ema_smoother_test.dart             EMA convergence and reset tests
    rate_limiter_test.dart             Throttle timing and reset tests
```

---

## License

See individual model licenses for the TFLite model in use. The current default model (vicksam/fer-model, FER-Plus) is MIT licensed.
