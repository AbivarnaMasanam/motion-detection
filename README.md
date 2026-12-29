# Abnormal Motion Detection — Elixir

A configurable computer vision application for detecting abnormal object motion in sequential conveyor-belt images. Objects are classified by movement rather than appearance. A Phoenix LiveView dashboard displays annotated frames, counts and processing metrics.

## Features

- Sequential image loading with natural filename ordering and selectable dataset folder.
- Configurable playback FPS, pause, resume and stop.
- Automatic or manual expected speed and direction configuration.
- Detection of stationary, slow, fast, reverse/wrong-direction and erratic motion.
- Green bounding boxes for normal motion, red for abnormal motion and yellow for insufficient motion information.
- Frame-wise normal, foreign, unknown and total counts.
- Adjustable segmentation, region of interest, matching and motion parameters.
- Optional CSV logging, report download and offline performance benchmarking.

## Technology stack

Elixir 1.20.5 / Erlang OTP 29 (development environment), Phoenix 1.8, Phoenix LiveView, Evision (OpenCV), Phoenix PubSub, NimbleCSV and Jason. Nx is installed in the project; the documented detection pipeline does not require a trained neural network.

## Setup and execution

From the project root, with compatible Elixir, Erlang and native Evision dependencies installed:

```bash
mix deps.get
mix assets.setup
mix assets.build
mix compile --warnings-as-errors
mix phx.server
```

Open http://localhost:4000. If port 4000 is occupied, stop the previous server before restarting. Place numbered images in a dataset folder such as `datasets/dataset_1/`.

## Architecture

```mermaid
flowchart TD
    A[Dataset folder] --> B[ImageLoader]
    B --> C[Preprocessor]
    C --> D[ObjectDetector]
    D --> E[MotionEstimator]
    E --> F[Classifier and ErraticDetector]
    F --> G[Visualizer and frame counts]
    D --> H[CalibrationRunner and Calibration]
    H --> E
    G --> I[StreamManager]
    I --> J[Phoenix PubSub]
    J --> K[LiveView dashboard]
    I --> L[CSVLogger]
    L --> M[CSV reports]
    M --> N[Benchmark runner]
    M --> O[ReportController download]
```

Calibration is performed before playback when enabled. The StreamManager schedules frames and retains previous object measurements. The Processor coordinates the per-frame vision pipeline.

## Module reference

| Module (under FruitMotionDetector unless noted) | Responsibility |
|---|---|
| DetectionConfig | Detection and playback parameters |
| Vision.ImageLoader | Load and naturally sort image paths; decode images |
| Vision.Preprocessor | Grayscale, Gaussian blur, threshold and morphological closing |
| Vision.ObjectDetector | Contours, bounding boxes, centroids, area and ROI filtering |
| Vision.MotionEstimator | Greedy one-to-one centroid/area matching and motion history |
| Motion.Calibration | Dominant motion group and median displacement calibration |
| Motion.Classifier | Motion-based normal, abnormal and unknown classification |
| Motion.ErraticDetector | Repeated changes in speed or direction |
| Vision.Visualizer | Bounding boxes, labels and counters |
| Pipeline.Processor | Per-frame pipeline and engine timing |
| Pipeline.CalibrationRunner | Collect calibration measurements from initial frames |
| Streaming.StreamManager | GenServer playback, state and PubSub updates |
| Reporting.CSVLogger | Per-session frame-wise CSV reports |
| Benchmarking.Benchmark | CSV-based throughput and latency statistics |
| FruitMotionDetectorWeb.DetectorLive | Dashboard and configuration events |
| FruitMotionDetectorWeb.ReportController | CSV report downloads |

## Detection algorithm

1. Convert each image to grayscale, blur, threshold and close small gaps in the binary mask.
2. Extract external contours and reject objects outside configured area and ROI limits.
3. Match current and previous detections using centroid distance and relative area change; accept each detection at most once.
4. Calculate displacement dx, dy; speed = sqrt(dx² + dy²); direction = atan2(dy, dx) in degrees. Image coordinates increase downward, so right is 0°, down 90° and left ±180°.
5. In automatic mode, estimate expected motion from the dominant cluster of nonstationary measurements using median displacement components. Manual mode uses supplied values.
6. Classify measured motion in priority order: stationary, erratic, wrong direction, slow, fast, normal. Unmatched objects are unknown until motion information becomes available.
7. Draw annotations, update counts, broadcast the frame and optionally append a CSV row.

Speed is measured in pixels per input frame, not physical velocity. Changing playback FPS does not change the expected displacement between source images.

## Configuration reference

| Parameter | Default | Meaning |
|---|---:|---|
| fps | 15 | Target playback rate (1–120) |
| threshold | 65 | Grayscale segmentation threshold |
| blur_size | 3 | Odd Gaussian kernel size |
| min_object_area | 50 | Minimum contour area, px² |
| max_object_area | 5000 | Maximum contour area, px² |
| top_margin / bottom_margin | 30 / 30 | Excluded vertical border, px |
| left_margin / right_margin | 0 / 0 | Excluded horizontal border, px |
| expected_speed | 6.0 | Expected displacement, px/frame |
| expected_direction | 0.0 | Expected angle, degrees |
| stationary_threshold | 0.5 | Stationary speed cutoff |
| speed_tolerance | 0.30 | Relative speed tolerance (30%) |
| direction_tolerance | 20.0 | Circular angular tolerance, degrees |
| auto_calibration | true | Infer expected motion |
| calibration_frames | 20 | Initial calibration window |
| min_calibration_samples | 10 | Minimum dominant-group samples |
| max_match_distance | 40.0 | Maximum centroid matching distance, px |
| max_area_change | 0.60 | Maximum relative contour area change |
| motion_history | 5 | Retained motion measurements |
| direction_change_threshold | 30.0 | Erratic angular change threshold |
| speed_change_threshold | 0.50 | Erratic speed change relative to expected speed |
| min_erratic_changes | 2 | Minimum irregular transitions |
| enable_logging | true | Write session CSV |

At 6 px/frame and 30% tolerance, the normal speed interval is 4.2–7.8 px/frame, provided direction and history also satisfy the classifier. At 9 px/frame it is 6.3–11.7 px/frame.

## Datasets and usage

Two synthetic datasets contain 120 JPEG images each. Dataset 1 calibrates to 6 px/frame, dataset 2 to 9 px/frame; both move right. Select a folder, enable automatic calibration and logging, choose 15 FPS, then start. For a new dataset, adjust segmentation, ROI and matching settings as needed; no source changes should be necessary for compatible scenes. Generalization beyond the two tested datasets is not yet established.

## Performance benchmarks

Reported local tests: nine complete sessions, 1,080 processed frame instances, including a repeat 15 FPS run. All eight planned dataset/FPS combinations completed 120/120 frames. The table uses the more recent Dataset 1 15 FPS run.

| Dataset | Target FPS | Actual backend FPS | FPS achievement | Engine FPS | Mean ms | P95 ms |
|---|---:|---:|---:|---:|---:|---:|
| 1 | 5 | 4.99 | 99.83% | 57.48 | 17.40 | 26.39 |
| 1 | 15 | 14.93 | 99.53% | 94.91 | 10.54 | 20.05 |
| 1 | 30 | 28.47 | 94.91% | 79.43 | 12.59 | 28.89 |
| 1 | 60 | 44.54 | 74.24% | 88.81 | 11.26 | 26.16 |
| 2 | 5 | 4.98 | 99.64% | 60.83 | 16.44 | 26.88 |
| 2 | 15 | 14.89 | 99.24% | 85.20 | 11.74 | 24.51 |
| 2 | 30 | 29.01 | 96.71% | 86.58 | 11.55 | 27.04 |
| 2 | 60 | 48.94 | 81.57% | 101.18 | 9.88 | 26.79 |

Engine FPS = 1000 / mean engine processing time in milliseconds. Actual backend FPS = (processed frames − 1) / seconds between first and last CSV timestamps. FPS achievement = actual / target × 100. P95 uses the nearest-rank percentile. These are backend performance measurements, not detection accuracy or browser-rendering measurements. Pauses and clock changes can distort timestamp-based estimates. Strict 60 FPS was not achieved.

Recommended demo setting: 15 FPS, where both datasets achieved approximately 99% of the target.

## Testing and reports

```bash
mix format
mix compile --warnings-as-errors
mix run scripts/test_sequence.exs dataset_1
mix run scripts/test_sequence.exs dataset_2
wc -l logs/*.csv
mix run --no-start scripts/benchmark_report.exs logs/dataset_1_20261228_080502_1.csv 120
```

Use an existing report filename if different. A complete 120-frame CSV contains 121 lines including the header. JSON benchmark reports are saved in `benchmark_results/`. To benchmark complete reports from these two datasets:

```bash
for report in logs/*.csv; do
  if [ "$(wc -l < "$report")" -eq 121 ]; then
    mix run --no-start scripts/benchmark_report.exs "$report" 120
  fi
done
```

Run `mix test` before submission. The generated Phoenix home-page test may need updating to reflect the dashboard replacing the original landing page; inspect actual failures rather than suppressing them.

## Limitations and future work

- No independent ground truth was available; numerical detection accuracy, precision and recall were not measured.
- Threshold-based segmentation is sensitive to illumination, contrast, overlapping objects and clutter.
- Greedy matching can confuse nearby or crossing objects; calibration assumes dominant motion is normal.
- Newly appearing objects and the first frame may be unknown. Counts are per-frame, not unique objects over a session.
- Erratic detection requires sufficient history. Playback is image-sequence based, not a live industrial camera integration.
- JPEG encoding, logging and scheduling add overhead. Browser FPS has not been measured.
- The singleton stream and local folder access are intended for a local demonstration, not a secured multi-user deployment.
- Future work: independent annotations, robust tracking, illumination adaptation, camera integration and asynchronous logging.


mix deps.get
mix assets.setup
mix assets.build
mix phx.server