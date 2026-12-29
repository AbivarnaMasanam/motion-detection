defmodule FruitMotionDetectorWeb.DetectorLive do
  use FruitMotionDetectorWeb, :live_view

  alias FruitMotionDetector.Streaming.StreamManager
  alias FruitMotionDetector.Reporting.CSVLogger

  # ==========================================
  # Mount dashboard
  # ==========================================

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      StreamManager.subscribe()
    end

    status = StreamManager.get_status()

    socket =
      assign(socket,
        page_title: "Abnormal Motion Detector",
        stream: status,
        datasets: available_datasets(),
        folder: status.folder || "datasets/dataset_1",
        config: status.config,
        reports: CSVLogger.list_reports(),
        error_message: nil
      )

    {:ok, socket}
  end

  # ==========================================
  # Start detection
  # ==========================================

  @impl true
  def handle_event("start", params, socket) do
    folder =
      params
      |> Map.get("folder", socket.assigns.folder)
      |> String.trim()

    with {:ok, config} <-
           build_config(params, socket.assigns.config),
         :ok <- StreamManager.start_stream(folder, config) do
      status = StreamManager.get_status()

      {:noreply,
       assign(socket,
         folder: folder,
         config: status.config,
         stream: status,
         reports: CSVLogger.list_reports(),
         error_message: nil
       )}
    else
      {:error, reason} ->
        {:noreply,
         assign(socket,
           error_message: format_error(reason)
         )}
    end
  end

  # ==========================================
  # Playback controls
  # ==========================================

  def handle_event("pause", _params, socket) do
    handle_control(socket, &StreamManager.pause/0)
  end

  def handle_event("resume", _params, socket) do
    handle_control(socket, &StreamManager.resume/0)
  end

  def handle_event("stop", _params, socket) do
    handle_control(socket, &StreamManager.stop/0)
  end

  # ==========================================
  # Change playback FPS
  # ==========================================

  def handle_event("change_fps", params, socket) do
    with {:ok, fps} <-
           parse_integer(
             params,
             "fps",
             socket.assigns.config.fps,
             1,
             120
           ),
         :ok <- StreamManager.set_fps(fps) do
      config = %{socket.assigns.config | fps: fps}

      {:noreply,
       assign(socket,
         config: config,
         stream: StreamManager.get_status(),
         error_message: nil
       )}
    else
      {:error, reason} ->
        {:noreply,
         assign(socket,
           error_message: format_error(reason)
         )}
    end
  end

  # ==========================================
  # Refresh datasets and reports
  # ==========================================

  def handle_event("refresh_datasets", _params, socket) do
    {:noreply, assign(socket, datasets: available_datasets())}
  end

  def handle_event("refresh_reports", _params, socket) do
    {:noreply, assign(socket, reports: CSVLogger.list_reports())}
  end

  # ==========================================
  # PubSub stream events
  # ==========================================

  @impl true
  def handle_info({event, status}, socket)
      when event in [
             :stream_started,
             :frame_processed,
             :stream_paused,
             :stream_resumed,
             :stream_stopped,
             :stream_completed
           ] do
    socket = assign(socket, stream: status)

    socket =
      if event in [
           :stream_started,
           :stream_stopped,
           :stream_completed
         ] do
        assign(socket, reports: CSVLogger.list_reports())
      else
        socket
      end

    socket =
      if event == :stream_started do
        assign(socket,
          config: status.config,
          folder: status.folder
        )
      else
        socket
      end

    {:noreply, socket}
  end

  def handle_info({:fps_changed, fps}, socket) do
    config = %{socket.assigns.config | fps: fps}

    stream =
      put_in(socket.assigns.stream.config.fps, fps)

    {:noreply,
     assign(socket,
       config: config,
       stream: stream
     )}
  end

  def handle_info({:stream_error, reason}, socket) do
    {:noreply,
     assign(socket,
       stream: StreamManager.get_status(),
       reports: CSVLogger.list_reports(),
       error_message: format_error(reason)
     )}
  end

  # ==========================================
  # Playback control helper
  # ==========================================

  defp handle_control(socket, action) do
    case action.() do
      :ok ->
        {:noreply,
         assign(socket,
           stream: StreamManager.get_status(),
           reports: CSVLogger.list_reports(),
           error_message: nil
         )}

      {:error, reason} ->
        {:noreply,
         assign(socket,
           error_message: format_error(reason)
         )}
    end
  end

  # ==========================================
  # Dataset discovery
  # ==========================================

  defp available_datasets do
    Path.wildcard("datasets/*")
    |> Enum.filter(&File.dir?/1)
    |> Enum.sort()
  end

  # ==========================================
  # Build detection configuration
  # ==========================================

  defp build_config(params, config) do
    integer_fields = [
      {:fps, 1, 120},
      {:threshold, 0, 255},
      {:blur_size, 1, 31},
      {:min_object_area, 1, 1_000_000},
      {:max_object_area, 1, 10_000_000},
      {:top_margin, 0, 10_000},
      {:bottom_margin, 0, 10_000},
      {:left_margin, 0, 10_000},
      {:right_margin, 0, 10_000},
      {:calibration_frames, 2, 10_000},
      {:min_calibration_samples, 1, 100_000},
      {:motion_history, 3, 100},
      {:min_erratic_changes, 1, 99}
    ]

    float_fields = [
      {:expected_speed, 0.001, 10_000.0},
      {:expected_direction, -360.0, 360.0},
      {:speed_tolerance, 0.0, 1.0},
      {:direction_tolerance, 0.0, 180.0},
      {:stationary_threshold, 0.0, 1000.0},
      {:max_match_distance, 0.1, 10_000.0},
      {:max_area_change, 0.0, 1.0},
      {:direction_change_threshold, 0.0, 180.0},
      {:speed_change_threshold, 0.0, 10.0}
    ]

    with {:ok, config} <-
           parse_config_fields(
             params,
             config,
             integer_fields,
             &parse_integer/5
           ),
         {:ok, config} <-
           parse_config_fields(
             params,
             config,
             float_fields,
             &parse_float/5
           ),
         config = %{
           config
           | auto_calibration: params["auto_calibration"] == "true",
             enable_logging: params["enable_logging"] == "true"
         },
         :ok <- validate_config(config) do
      {:ok, config}
    end
  end

  # ==========================================
  # Configuration field parser
  # ==========================================

  defp parse_config_fields(params, config, fields, parser) do
    Enum.reduce_while(fields, {:ok, config}, fn
      {field, min, max}, {:ok, current_config} ->
        key = Atom.to_string(field)
        default = Map.fetch!(current_config, field)

        case parser.(params, key, default, min, max) do
          {:ok, value} ->
            updated_config =
              Map.put(current_config, field, value)

            {:cont, {:ok, updated_config}}

          {:error, reason} ->
            {:halt, {:error, reason}}
        end
    end)
  end

  # ==========================================
  # Configuration validation
  # ==========================================

  defp validate_config(config) do
    cond do
      rem(config.blur_size, 2) == 0 ->
        {:error, "Gaussian blur size must be odd"}

      config.min_object_area > config.max_object_area ->
        {:error, "Minimum object area cannot exceed maximum object area"}

      config.min_erratic_changes >= config.motion_history ->
        {:error, "Minimum erratic changes must be less than motion history"}

      not config.auto_calibration and
          config.stationary_threshold >= config.expected_speed ->
        {:error, "Stationary threshold must be less than expected speed"}

      not config.auto_calibration and
          config.stationary_threshold >=
            config.expected_speed * (1 - config.speed_tolerance) ->
        {:error, "Stationary threshold overlaps the normal speed range"}

      true ->
        :ok
    end
  end

  # ==========================================
  # Numeric parsers
  # ==========================================

  defp parse_integer(params, key, default, min, max) do
    value =
      params
      |> Map.get(key, default)
      |> to_string()
      |> String.trim()

    case Integer.parse(value) do
      {number, ""} when number >= min and number <= max ->
        {:ok, number}

      _ ->
        {:error, "#{key} must be between #{min} and #{max}"}
    end
  end

  defp parse_float(params, key, default, min, max) do
    value =
      params
      |> Map.get(key, default)
      |> to_string()
      |> String.trim()

    case Float.parse(value) do
      {number, ""} when number >= min and number <= max ->
        {:ok, number}

      _ ->
        {:error, "#{key} must be between #{min} and #{max}"}
    end
  end

  # ==========================================
  # Display helpers
  # ==========================================

  defp progress(stream) do
    if stream.total_frames > 0 do
      round(stream.current_frame / stream.total_frames * 100)
    else
      0
    end
  end

  defp format_number(number, decimals \\ 2)

  defp format_number(number, decimals) when is_number(number) do
    :erlang.float_to_binary(number / 1, decimals: decimals)
  end

  defp format_number(_number, decimals), do: format_number(0, decimals)

  defp format_error(reason) when is_binary(reason), do: reason
  defp format_error(reason), do: inspect(reason)
end
