defmodule FruitMotionDetectorWeb.PageControllerTest do
  use FruitMotionDetectorWeb.ConnCase

  import Phoenix.LiveViewTest

  alias FruitMotionDetector.Streaming.StreamManager

  test "GET /", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/")
    assert has_element?(view, "#detection-config")
  end

  test "advanced controls belong to the detection form and lock during playback", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/")

    fields =
      ~w(blur_size top_margin bottom_margin left_margin right_margin
                max_match_distance max_area_change calibration_frames min_calibration_samples
                motion_history direction_change_threshold speed_change_threshold min_erratic_changes)

    for name <- fields do
      assert has_element?(view, "input[name=#{name}][form=detection-config]:not([disabled])")
    end

    for state <- [:running, :paused] do
      status = %{StreamManager.get_status() | status: state}
      send(view.pid, {:frame_processed, status})

      for name <- fields do
        assert has_element?(view, "input[name=#{name}][form=detection-config][disabled]")
      end
    end
  end

  test "Start submits advanced settings to the stream manager", %{conn: conn} do
    on_exit(fn -> StreamManager.stop() end)
    {:ok, view, _html} = live(conn, ~p"/")

    view
    |> form("#detection-config", %{
      "folder" => "datasets/dataset_1",
      "auto_calibration" => "true",
      "enable_logging" => "false",
      "fps" => "1",
      "top_margin" => "40",
      "bottom_margin" => "40",
      "max_match_distance" => "150",
      "calibration_frames" => "21"
    })
    |> render_submit()

    status = StreamManager.get_status()
    assert status.status == :running
    assert status.config.top_margin == 40
    assert status.config.bottom_margin == 40
    assert status.config.max_match_distance == 150.0
    assert status.config.calibration_frames == 21
  end

  test "calibration fills the form with values matching its decimal steps", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/")
    status = StreamManager.get_status()

    config = %{
      status.config
      | expected_speed: 30.004166377354995,
        expected_direction: 0.9548412538721887,
        auto_calibration: true
    }

    send(view.pid, {:stream_started, %{status | config: config}})

    assert has_element?(
             view,
             "#detection-config input[name=expected_speed][value='30.004'][step='0.001']"
           )

    assert has_element?(
             view,
             "#detection-config input[name=expected_direction][value='1.0'][step='0.1']"
           )
  end
end
