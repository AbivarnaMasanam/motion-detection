alias FruitMotionDetector.DetectionConfig
alias FruitMotionDetector.Vision.ImageLoader

alias FruitMotionDetector.Pipeline.{
  Processor,
  CalibrationRunner
}

# Select dataset from command-line arguments
dataset = List.first(System.argv()) || "dataset_1"

dataset_path = Path.join("datasets", dataset)
output_path = Path.join("output", dataset)

config = %DetectionConfig{}

# Load dataset
{:ok, images} = ImageLoader.load_dataset(dataset_path)

IO.puts("\n========================================")
IO.puts("FRUIT MOTION DETECTION - SEQUENCE TEST")
IO.puts("========================================")
IO.puts("Dataset: #{dataset}")
IO.puts("Total frames: #{length(images)}")

# Automatic calibration
{:ok, calibrated_config} =
  CalibrationRunner.run(images, config)

IO.puts("\nCalibration completed")

IO.puts("Expected speed: #{calibrated_config.expected_speed} px/frame")

IO.puts("Expected direction: #{calibrated_config.expected_direction} degrees")

File.mkdir_p!(output_path)

IO.puts("\nProcessing frames...\n")

sequence_start = System.monotonic_time(:microsecond)

# Process every image sequentially
{_previous, results} =
  images
  |> Enum.with_index(1)
  |> Enum.reduce({[], []}, fn {path, index}, {previous, results} ->
    {:ok, image} = ImageLoader.read_image(path)

    result =
      Processor.process(
        image,
        previous,
        calibrated_config
      )

    filename =
      index
      |> Integer.to_string()
      |> String.pad_leading(4, "0")

    output_file =
      Path.join(output_path, "frame_#{filename}.jpg")

    Evision.imwrite(output_file, result.image)

    IO.puts(
      "Frame #{filename} | " <>
        "Normal: #{result.counts.normal} | " <>
        "Foreign: #{result.counts.abnormal} | " <>
        "Unknown: #{result.counts.unknown} | " <>
        "Total: #{result.counts.total} | " <>
        "Time: #{Float.round(result.processing_time_ms, 2)} ms | " <>
        "FPS: #{Float.round(result.processing_fps, 2)}"
    )

    summary = %{
      frame: index,
      counts: result.counts,
      processing_time_ms: result.processing_time_ms
    }

    {result.objects, [summary | results]}
  end)

sequence_elapsed =
  System.monotonic_time(:microsecond) - sequence_start

results = Enum.reverse(results)

# Performance calculation
total_frames = length(results)

processing_times =
  Enum.map(results, & &1.processing_time_ms)

average_ms = Enum.sum(processing_times) / total_frames

average_fps = 1000 / max(average_ms, 0.001)

end_to_end_fps =
  total_frames * 1_000_000 / max(sequence_elapsed, 1)

IO.puts("\n========================================")
IO.puts("PROCESSING SUMMARY")
IO.puts("========================================")

IO.puts("Dataset: #{dataset}")
IO.puts("Processed frames: #{total_frames}")
IO.puts("Average time: #{Float.round(average_ms, 2)} ms")
IO.puts("Minimum time: #{Float.round(Enum.min(processing_times), 2)} ms")
IO.puts("Maximum time: #{Float.round(Enum.max(processing_times), 2)} ms")
IO.puts("Average engine FPS: #{Float.round(average_fps, 2)}")
IO.puts("End-to-end FPS: #{Float.round(end_to_end_fps, 2)}")
IO.puts("Output folder: #{output_path}")

IO.puts("========================================")
