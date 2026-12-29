defmodule FruitMotionDetector.Pipeline.Processor do
  alias FruitMotionDetector.DetectionConfig

  alias FruitMotionDetector.Vision.{
    Preprocessor,
    ObjectDetector,
    MotionEstimator,
    Visualizer
  }

  alias FruitMotionDetector.Motion.Classifier

  def detect_objects(image, %DetectionConfig{} = config) do
    processed = Preprocessor.process(image, config)

    ObjectDetector.detect(processed.mask, config)
  end

  def process(image, previous_objects, %DetectionConfig{} = config) do
    started_at = System.monotonic_time(:microsecond)

    current_objects = detect_objects(image, config)

    motion_objects =
      MotionEstimator.estimate(
        previous_objects,
        current_objects,
        config
      )

    classified =
      Classifier.classify_all(motion_objects, config)

    counts = Classifier.count(classified)

    annotated =
      Visualizer.draw_motion(image, classified)

    elapsed =
      System.monotonic_time(:microsecond) - started_at

    %{
      image: annotated,
      objects: classified,
      classified_objects: classified,
      counts: counts,
      processing_time_ms: elapsed / 1000,
      processing_fps: 1_000_000 / max(elapsed, 1)
    }
  end
end
