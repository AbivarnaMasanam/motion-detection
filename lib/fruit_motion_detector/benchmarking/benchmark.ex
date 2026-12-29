defmodule FruitMotionDetector.Benchmarking.Benchmark do
  alias NimbleCSV.RFC4180, as: CSV

  @required_columns [
    "timestamp",
    "dataset",
    "frame_number",
    "processing_time_ms",
    "target_fps"
  ]

  # ==========================================
  # Analyze CSV report
  # ==========================================

  def analyze(report_path, expected_frames \\ 120) do
    with {:ok, content} <- File.read(report_path),
         {:ok, rows} <- parse_report(content),
         :ok <- validate_rows(rows, expected_frames) do
      calculate_metrics(rows, expected_frames)
    end
  end

  # ==========================================
  # Parse report
  # ==========================================

  defp parse_report(content) do
    case CSV.parse_string(content, skip_headers: false) do
      [headers | rows] when rows != [] ->
        if Enum.all?(@required_columns, &(&1 in headers)) and
             Enum.all?(rows, &(length(&1) == length(headers))) do
          parsed_rows =
            Enum.map(rows, fn row ->
              headers
              |> Enum.zip(row)
              |> Map.new()
            end)

          {:ok, parsed_rows}
        else
          {:error, :invalid_report_columns}
        end

      _ ->
        {:error, :empty_report}
    end
  rescue
    _ -> {:error, :invalid_csv}
  end

  # ==========================================
  # Validate report
  # ==========================================

  defp validate_rows(rows, expected_frames) do
    try do
      frames =
        Enum.map(rows, fn row ->
          String.to_integer(row["frame_number"])
        end)

      datasets =
        rows
        |> Enum.map(& &1["dataset"])
        |> Enum.uniq()

      valid_times =
        Enum.all?(rows, fn row ->
          parse_number(row["processing_time_ms"]) > 0
        end)

      cond do
        not is_integer(expected_frames) or expected_frames <= 0 ->
          {:error, :invalid_expected_frames}

        length(datasets) != 1 ->
          {:error, :multiple_datasets}

        frames != Enum.to_list(1..length(rows)) ->
          {:error, :invalid_frame_sequence}

        length(rows) > expected_frames ->
          {:error, :unexpected_frame_count}

        not valid_times ->
          {:error, :invalid_processing_time}

        true ->
          :ok
      end
    rescue
      _ -> {:error, :invalid_report_values}
    end
  end

  # ==========================================
  # Calculate benchmark metrics
  # ==========================================

  defp calculate_metrics(rows, expected_frames) do
    processing_times =
      Enum.map(rows, fn row ->
        parse_number(row["processing_time_ms"])
      end)

    timestamps =
      Enum.map(rows, fn row ->
        {:ok, timestamp, _offset} =
          DateTime.from_iso8601(row["timestamp"])

        timestamp
      end)

    target_fps_values =
      rows
      |> Enum.map(fn row ->
        String.to_integer(row["target_fps"])
      end)
      |> Enum.uniq()

    frame_count = length(rows)

    average_time =
      Enum.sum(processing_times) / frame_count

    engine_fps = 1000 / average_time

    elapsed_seconds =
      DateTime.diff(
        List.last(timestamps),
        List.first(timestamps),
        :microsecond
      ) / 1_000_000

    actual_fps =
      if elapsed_seconds > 0 and frame_count > 1 do
        (frame_count - 1) / elapsed_seconds
      else
        nil
      end

    target_fps =
      case target_fps_values do
        [fps] when fps > 0 -> fps
        _ -> nil
      end

    fps_achievement =
      if actual_fps && target_fps do
        actual_fps / target_fps * 100
      else
        nil
      end

    {:ok,
     %{
       dataset: hd(rows)["dataset"],
       expected_frames: expected_frames,
       processed_frames: frame_count,
       completion_rate: frame_count / expected_frames * 100,
       target_fps: target_fps,
       average_processing_time_ms: average_time,
       minimum_processing_time_ms: Enum.min(processing_times),
       maximum_processing_time_ms: Enum.max(processing_times),
       p95_processing_time_ms: percentile(processing_times, 0.95),
       engine_fps: engine_fps,
       actual_streaming_fps: actual_fps,
       elapsed_seconds: elapsed_seconds,
       fps_achievement: fps_achievement
     }}
  rescue
    _ -> {:error, :invalid_benchmark_data}
  end

  # ==========================================
  # Calculate percentile
  # ==========================================

  defp percentile(values, percentile) do
    sorted = Enum.sort(values)

    index =
      max(
        0,
        ceil(length(sorted) * percentile) - 1
      )

    Enum.at(sorted, index)
  end

  # ==========================================
  # Numeric parser
  # ==========================================

  defp parse_number(value) do
    case Float.parse(value) do
      {number, ""} -> number
      _ -> raise ArgumentError, "Invalid number"
    end
  end
end
