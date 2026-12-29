# Hackathon demonstration guide

## Suggested five-minute presentation

**0:00–0:40 — Problem.** Conveyor monitoring should identify objects moving abnormally, regardless of their appearance. Our Elixir application detects deviations from expected speed and direction in sequential images.

**0:40–1:20 — Architecture.** Explain Evision segmentation and contours, centroid matching, displacement and direction, dominant-motion calibration, rule-based classification, GenServer scheduling and LiveView visualization.

**1:20–2:30 — Dataset 1.** Select dataset_1, enable automatic calibration and logging, set 5 FPS for visibility and start. Show expected speed 6 px/frame, green normal boxes, red abnormal boxes and yellow unknowns. Explain stationary, slow, fast, reverse and erratic motion. Pause and resume before completion. Show frame-wise counts.

**2:30–3:20 — Dataset 2.** Start dataset_2 at 15 FPS with automatic calibration. Show expected speed 9 px/frame without changing source code. Explain manual configuration and advanced settings. Do not claim this is an independently held-out dataset.

**3:20–4:10 — Reports and performance.** Download a completed CSV, show frame counts and processing metrics, then show benchmark JSON. Nine complete runs processed 1,080 frame instances. At 15 FPS both datasets achieved approximately 99% of target; highest measured backend streaming rate was 48.94 FPS, and best mean engine throughput was 101.18 FPS.

**4:10–5:00 — Conclusion.** The application supports configurable motion-based monitoring and reproducible performance measurements. Independent accuracy validation and real-camera testing remain future work.

## Likely evaluator questions

| Question | Suggested answer |
|---|---|
| Why Elixir? | OTP GenServer provides managed playback state and scheduling; PubSub and LiveView provide responsive updates. Evision supplies native vision operations. |
| Is this AI or deep learning? | It is a classical computer vision and rule-based motion analysis system, not a trained neural network. |
| How do you identify foreign objects? | By abnormal motion relative to the expected conveyor motion, not by material or fruit species. |
| How do you calculate speed? | Euclidean displacement of matched centroids between consecutive input frames, in pixels per frame. |
| Why unknown objects? | The first observation has no prior matched centroid, so its motion cannot yet be measured. |
| How does calibration work? | Collect nonstationary measurements from initial frames, identify a dominant speed/direction group and estimate median displacement. It assumes normal motion dominates. |
| What about unseen datasets? | Folder and detection settings are configurable; compatible datasets can be processed without editing source. We tested two synthetic datasets, not broad real-world generalization. |
| Why is engine FPS higher than playback FPS? | Engine timing excludes some decoding, encoding, logging and scheduling overhead. Playback is also capped by the selected target. |
| Is 60 FPS supported? | It is configurable, but measured backend rates at that target were 44.54 and 48.94 FPS. All frames completed. |
| What is detection accuracy? | Not quantified: independent ground truth was unavailable. The reported percentages describe FPS achievement and frame completion, not accuracy. |
| What happens with overlapping objects? | Contours may merge and greedy matching may fail. More robust segmentation and tracking are future improvements. |
| Does the system count unique fruits? | No, it reports per-frame detections and classifications. |

## Final submission checklist

- [ ] Format and compile without warnings.
- [ ] Run `mix test`; investigate failures, including generated landing-page tests.
- [ ] Verify both datasets complete at 15 FPS and calibrate to 6 and 9 px/frame.
- [ ] Verify pause, resume, stop and changing FPS during playback; check for LiveView crashes.
- [ ] Verify manual calibration and advanced configuration validation.
- [ ] Verify CSV download opens and completed report has 121 lines.
- [ ] Verify logging disabled produces no new report.
- [ ] Include README.md, source, mix.exs, mix.lock, config, assets, scripts and required sample datasets.
- [ ] Include representative complete CSV and benchmark JSON files if submission permits.
- [ ] Exclude deps, _build, node_modules, editor caches and credentials. Do not include production secrets.
- [ ] Capture dashboard screenshots and optionally a short demo recording.
- [ ] Test setup from a clean copy before submitting.

The guide is based on the implementation and terminal results reported in the conversation. Final UI checks and clean-install verification must be performed locally.