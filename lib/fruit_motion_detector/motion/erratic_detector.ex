defmodule FruitMotionDetector.Motion.ErraticDetector do
  alias FruitMotionDetector.DetectionConfig

  def erratic?(object, %DetectionConfig{} = config) do
    history = Map.get(object, :history, [])

    if length(history) < 3 do
      false
    else
      irregular_direction?(history, config) or
        irregular_speed?(history, config)
    end
  end

  defp irregular_direction?(history, config) do
    changes =
      history
      |> Enum.chunk_every(2, 1, :discard)
      |> Enum.count(fn [current, previous] ->
        is_number(current.direction) and
          is_number(previous.direction) and
          current.speed > config.stationary_threshold and
          previous.speed > config.stationary_threshold and
          angle_difference(
            current.direction,
            previous.direction
          ) > config.direction_change_threshold
      end)

    changes >= config.min_erratic_changes
  end

  defp irregular_speed?(history, config) do
    changes =
      history
      |> Enum.chunk_every(2, 1, :discard)
      |> Enum.count(fn [current, previous] ->
        difference =
          abs(current.speed - previous.speed)

        relative_change =
          difference / max(config.expected_speed, 0.001)

        relative_change > config.speed_change_threshold
      end)

    changes >= config.min_erratic_changes
  end

  defp angle_difference(a, b) do
    difference = abs(a - b)
    wrapped = :math.fmod(difference, 360.0)

    min(wrapped, 360.0 - wrapped)
  end
end
