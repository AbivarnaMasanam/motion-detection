defmodule FruitMotionDetector.Streaming.StreamManager do
  use GenServer

  alias FruitMotionDetector.DetectionConfig
  alias FruitMotionDetector.Vision.ImageLoader
  alias FruitMotionDetector.Reporting.CSVLogger

  alias FruitMotionDetector.Pipeline.{
    Processor,
    CalibrationRunner
  }

  require Logger

  @topic "motion_stream"

  # ==========================================
  # Public API
  # ==========================================

  def start_link(_opts) do
    GenServer.start_link(__MODULE__, %{}, name: __MODULE__)
  end

  def start_stream(folder, config \\ %DetectionConfig{}) do
    GenServer.call(
      __MODULE__,
      {:start_stream, folder, config},
      :infinity
    )
  end

  def pause do
    GenServer.call(__MODULE__, :pause)
  end

  def resume do
    GenServer.call(__MODULE__, :resume)
  end

  def stop do
    GenServer.call(__MODULE__, :stop)
  end

  def set_fps(fps) do
    GenServer.call(__MODULE__, {:set_fps, fps})
  end

  def get_status do
    GenServer.call(__MODULE__, :get_status)
  end

  def subscribe do
    Phoenix.PubSub.subscribe(
      FruitMotionDetector.PubSub,
      @topic
    )
  end

  # ==========================================
  # Initial state
  # ==========================================

  @impl true
  def init(_) do
    {:ok, initial_state()}
  end

  defp initial_state do
    %{
      status: :idle,
      folder: nil,
      images: [],
      remaining_images: [],
      total_frames: 0,
      current_frame: 0,
      previous_objects: [],
      config: %DetectionConfig{},
      timer_ref: nil,
      tick_token: nil,
      counts: %{
        normal: 0,
        abnormal: 0,
        unknown: 0,
        total: 0
      },
      processing_time_ms: 0.0,
      processing_fps: 0.0,
      latest_frame: nil,
      log_file: nil,
      logging_error: nil
    }
  end

  # ==========================================
  # Start stream
  # ==========================================

  @impl true
  def handle_call(
        {:start_stream, folder, config},
        _from,
        state
      ) do
    with true <- valid_fps?(config.fps),
         {:ok, images} <- ImageLoader.load_dataset(folder),
         false <- Enum.empty?(images),
         {:ok, calibrated_config} <-
           CalibrationRunner.run(images, config),
         {:ok, log_file} <-
           create_log_session(folder, calibrated_config) do
      cancel_timer(state)

      new_state = %{
        initial_state()
        | status: :running,
          folder: folder,
          images: images,
          remaining_images: images,
          total_frames: length(images),
          config: calibrated_config,
          log_file: log_file,
          logging_error: nil
      }

      new_state = schedule_next(new_state, 0)

      broadcast({
        :stream_started,
        public_status(new_state)
      })

      {:reply, :ok, new_state}
    else
      {:error, reason} ->
        {:reply, {:error, reason}, state}

      false ->
        {:reply, {:error, :invalid_fps}, state}

      true ->
        {:reply, {:error, :empty_dataset}, state}
    end
  end

  # ==========================================
  # Pause stream
  # ==========================================

  def handle_call(:pause, _from, %{status: :running} = state) do
    new_state =
      state
      |> cancel_timer()
      |> Map.put(:status, :paused)

    broadcast({
      :stream_paused,
      public_status(new_state)
    })

    {:reply, :ok, new_state}
  end

  def handle_call(:pause, _from, state) do
    {:reply, {:error, :not_running}, state}
  end

  # ==========================================
  # Resume stream
  # ==========================================

  def handle_call(:resume, _from, %{status: :paused} = state) do
    new_state =
      state
      |> Map.put(:status, :running)
      |> schedule_next(0)

    broadcast({
      :stream_resumed,
      public_status(new_state)
    })

    {:reply, :ok, new_state}
  end

  def handle_call(:resume, _from, state) do
    {:reply, {:error, :not_paused}, state}
  end

  # ==========================================
  # Stop stream
  # ==========================================

  def handle_call(:stop, _from, state) do
    cancel_timer(state)

    new_state = initial_state()

    broadcast({
      :stream_stopped,
      public_status(new_state)
    })

    {:reply, :ok, new_state}
  end

  # ==========================================
  # Change FPS
  # ==========================================

  def handle_call({:set_fps, fps}, _from, state) do
    if valid_fps?(fps) do
      config = %{state.config | fps: fps}
      new_state = %{state | config: config}

      broadcast({:fps_changed, fps})

      {:reply, :ok, new_state}
    else
      {:reply, {:error, :invalid_fps}, state}
    end
  end

  # ==========================================
  # Get current status
  # ==========================================

  def handle_call(:get_status, _from, state) do
    {:reply, public_status(state), state}
  end

  # ==========================================
  # Process next frame
  # ==========================================

  @impl true
  def handle_info(
        {:process_next_frame, token},
        %{
          status: :running,
          tick_token: token,
          remaining_images: [path | rest]
        } = state
      ) do
    started_at = System.monotonic_time(:microsecond)

    state = %{state | timer_ref: nil, tick_token: nil}

    with {:ok, image} <- ImageLoader.read_image(path),
         result <-
           Processor.process(
             image,
             state.previous_objects,
             state.config
           ),
         {:ok, encoded_image} <- encode_image(result.image) do
      frame_number = state.current_frame + 1

      new_state = %{
        state
        | current_frame: frame_number,
          remaining_images: rest,
          previous_objects: result.objects,
          counts: result.counts,
          processing_time_ms: result.processing_time_ms,
          processing_fps: result.processing_fps,
          latest_frame: encoded_image
      }

      # Write the current frame results to CSV
      new_state =
        log_processed_frame(
          new_state,
          path,
          result
        )

      # Send updated results to the LiveView dashboard
      broadcast({
        :frame_processed,
        public_status(new_state)
      })

      if Enum.empty?(rest) do
        completed_state = %{
          new_state
          | status: :completed
        }

        broadcast({
          :stream_completed,
          public_status(completed_state)
        })

        {:noreply, completed_state}
      else
        elapsed_ms =
          (System.monotonic_time(:microsecond) - started_at) /
            1000

        interval_ms = 1000 / new_state.config.fps

        delay =
          max(0, round(interval_ms - elapsed_ms))

        {:noreply, schedule_next(new_state, delay)}
      end
    else
      {:error, reason} ->
        failed_state = %{state | status: :error}

        broadcast({:stream_error, reason})

        {:noreply, failed_state}
    end
  end

  # Ignore stale timer messages after pause or stop
  def handle_info({:process_next_frame, _token}, state) do
    {:noreply, state}
  end

  # ==========================================
  # CSV logging helpers
  # ==========================================

  defp create_log_session(folder, config) do
    if config.enable_logging do
      CSVLogger.create_session(folder)
    else
      {:ok, nil}
    end
  end

  # Skip logging when disabled or unavailable
  defp log_processed_frame(
         %{log_file: nil} = state,
         _path,
         _result
       ) do
    state
  end

  # Append the current frame to the session report
  defp log_processed_frame(state, path, result) do
    case CSVLogger.log_frame(
           state.log_file,
           state.folder,
           state.current_frame,
           path,
           result,
           state.config
         ) do
      :ok ->
        state

      {:error, reason} ->
        message =
          "CSV logging failed: #{inspect(reason)}"

        Logger.warning(message)

        %{
          state
          | logging_error: message,
            log_file: nil
        }
    end
  end

  # ==========================================
  # General helper functions
  # ==========================================

  defp valid_fps?(fps) do
    is_integer(fps) and fps >= 1 and fps <= 120
  end

  defp schedule_next(state, delay) do
    token = make_ref()

    timer_ref =
      Process.send_after(
        self(),
        {:process_next_frame, token},
        delay
      )

    %{
      state
      | timer_ref: timer_ref,
        tick_token: token
    }
  end

  defp cancel_timer(state) do
    if state.timer_ref do
      Process.cancel_timer(state.timer_ref)
    end

    %{
      state
      | timer_ref: nil,
        tick_token: nil
    }
  end

  defp encode_image(image) do
    case Evision.imencode(".jpg", image) do
      binary when is_binary(binary) ->
        {:ok, "data:image/jpeg;base64," <> Base.encode64(binary)}

      {:ok, binary} when is_binary(binary) ->
        {:ok, "data:image/jpeg;base64," <> Base.encode64(binary)}

      {:error, reason} ->
        {:error, reason}

      _ ->
        {:error, :image_encoding_failed}
    end
  end

  defp broadcast(message) do
    Phoenix.PubSub.broadcast(
      FruitMotionDetector.PubSub,
      @topic,
      message
    )
  end

  # ==========================================
  # Public stream status
  # ==========================================

  defp public_status(state) do
    Map.take(state, [
      :status,
      :folder,
      :total_frames,
      :current_frame,
      :config,
      :counts,
      :processing_time_ms,
      :processing_fps,
      :latest_frame,
      :log_file,
      :logging_error
    ])
  end
end
