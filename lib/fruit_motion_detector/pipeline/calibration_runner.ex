defmodule FruitMotionDetector.Pipeline.CalibrationRunner do
  alias FruitMotionDetector.DetectionConfig
  alias FruitMotionDetector.Vision.ImageLoader
  alias FruitMotionDetector.Vision.MotionEstimator
  alias FruitMotionDetector.Motion.Calibration
  alias FruitMotionDetector.Pipeline.Processor

  def run(images, %DetectionConfig{} = config) do
    if config.auto_calibration do
      {_previous, collected} =
        images
        |> Enum.take(config.calibration_frames)
        |> Enum.reduce({[], []}, fn path, {previous, collected} ->
          case ImageLoader.read_image(path) do
            {:ok, image} ->
              current =
                Processor.detect_objects(image, config)

              motion =
                MotionEstimator.estimate(
                  previous,
                  current,
                  config
                )

              {current, motion ++ collected}

            {:error, _reason} ->
              {[], collected}
          end
        end)

      Calibration.calibrate(collected, config)
    else
      {:ok, config}
    end
  end
end
