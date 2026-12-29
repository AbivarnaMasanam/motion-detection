defmodule FruitMotionDetector.Reporting.CSVLogger do
  alias NimbleCSV.RFC4180, as: CSV

  @log_dir "logs"

  @headers [
    "timestamp",
    "dataset",
    "frame_number",
    "image_filename",
    "normal_count",
    "foreign_count",
    "unknown_count",
    "total_count",
    "processing_time_ms",
    "processing_fps",
    "target_fps",
    "expected_speed_px_per_frame",
    "expected_direction_degrees",
    "speed_tolerance",
    "direction_tolerance",
    "auto_calibration"
  ]

  # Create a separate report for each session
  def create_session(folder) do
    dataset =
      folder
      |> Path.expand()
      |> Path.basename()
      |> String.replace(~r/[^a-zA-Z0-9_-]/, "_")

    timestamp =
      DateTime.utc_now()
      |> Calendar.strftime("%Y%m%d_%H%M%S")

    unique_id = System.unique_integer([:positive, :monotonic])

    filename =
      "#{dataset}_#{timestamp}_#{unique_id}.csv"

    path = Path.join(@log_dir, filename)

    with :ok <- File.mkdir_p(@log_dir),
         :ok <-
           File.write(
             path,
             CSV.dump_to_iodata([@headers]),
             [:exclusive]
           ) do
      {:ok, path}
    end
  end

  # Append one row for each processed frame
  def log_frame(path, folder, frame_number, image_path, result, config) do
    row = [
      DateTime.utc_now() |> DateTime.to_iso8601(),
      folder |> Path.expand() |> Path.basename(),
      frame_number,
      Path.basename(image_path),
      result.counts.normal,
      result.counts.abnormal,
      result.counts.unknown,
      result.counts.total,
      format_number(result.processing_time_ms),
      format_number(result.processing_fps),
      config.fps,
      format_number(config.expected_speed),
      format_number(config.expected_direction),
      format_number(config.speed_tolerance),
      format_number(config.direction_tolerance),
      to_string(config.auto_calibration)
    ]

    data =
      row
      |> Enum.map(&to_string/1)
      |> then(&CSV.dump_to_iodata([&1]))

    File.write(path, data, [:append])
  end

  # Retrieve generated reports
  def list_reports do
    Path.wildcard(Path.join(@log_dir, "*.csv"))
    |> Enum.filter(&File.regular?/1)
    |> Enum.sort(:desc)
  end

  defp format_number(number) do
    :erlang.float_to_binary(number / 1, decimals: 4)
  end
end
