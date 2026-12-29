defmodule FruitMotionDetector.Vision.MotionEstimator do
  alias FruitMotionDetector.DetectionConfig

  def estimate(previous_objects, current_objects, %DetectionConfig{} = config) do
    candidates =
      for {previous, pi} <- Enum.with_index(previous_objects),
          {current, ci} <- Enum.with_index(current_objects),
          distance = distance(previous.centroid, current.centroid),
          distance <= config.max_match_distance,
          area_change(previous, current) <= config.max_area_change do
        {distance, pi, ci}
      end

    matches =
      candidates
      |> Enum.sort()
      |> Enum.reduce(
        {%{}, MapSet.new(), MapSet.new()},
        fn {_distance, pi, ci}, {matches, used_prev, used_curr} = acc ->
          if MapSet.member?(used_prev, pi) or
               MapSet.member?(used_curr, ci) do
            acc
          else
            {
              Map.put(matches, ci, pi),
              MapSet.put(used_prev, pi),
              MapSet.put(used_curr, ci)
            }
          end
        end
      )
      |> elem(0)

    current_objects
    |> Enum.with_index()
    |> Enum.map(fn {current, ci} ->
      case Map.fetch(matches, ci) do
        {:ok, pi} ->
          previous = Enum.at(previous_objects, pi)
          calculate_motion(previous, current, config)

        :error ->
          Map.merge(current, %{
            dx: nil,
            dy: nil,
            speed: nil,
            direction: nil,
            motion_status: :unknown
          })
      end
    end)
  end

  defp calculate_motion(previous, current, config) do
    {px, py} = previous.centroid
    {cx, cy} = current.centroid

    dx = cx - px
    dy = cy - py

    speed = :math.sqrt(dx * dx + dy * dy)

    direction =
      if speed == 0 do
        nil
      else
        :math.atan2(dy, dx) * 180.0 / :math.pi()
      end

    measurement = %{
      dx: dx,
      dy: dy,
      speed: speed,
      direction: direction
    }

    history =
      [measurement | Map.get(previous, :history, [])]
      |> Enum.take(config.motion_history)

    Map.merge(current, %{
      previous_centroid: previous.centroid,
      dx: dx,
      dy: dy,
      speed: speed,
      direction: direction,
      history: history,
      motion_status: :measured
    })
  end

  defp distance({x1, y1}, {x2, y2}) do
    dx = x2 - x1
    dy = y2 - y1

    :math.sqrt(dx * dx + dy * dy)
  end

  defp area_change(previous, current) do
    abs(current.area - previous.area) /
      max(previous.area, 1.0)
  end
end
