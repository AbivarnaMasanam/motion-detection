defmodule FruitMotionDetector.Motion.Calibration do
  alias FruitMotionDetector.DetectionConfig

  def calibrate(motion_objects, %DetectionConfig{} = config) do
    moving_objects =
      Enum.filter(motion_objects, fn object ->
        object.motion_status == :measured and
          is_number(object.speed) and
          object.speed > config.stationary_threshold
      end)

    case moving_objects do
      [] ->
        {:error, :insufficient_motion_data}

      objects ->
        dominant = dominant_group(objects, config)

        if length(dominant) < config.min_calibration_samples do
          {:error, :insufficient_calibration_samples}
        else
          dx = median(Enum.map(dominant, & &1.dx))
          dy = median(Enum.map(dominant, & &1.dy))

          speed = :math.sqrt(dx * dx + dy * dy)

          direction =
            :math.atan2(dy, dx) * 180.0 / :math.pi()

          {:ok,
           %{
             config
             | expected_speed: speed,
               expected_direction: direction
           }}
        end
    end
  end

  defp dominant_group(objects, config) do
    objects
    |> Enum.map(fn candidate ->
      Enum.filter(objects, fn object ->
        speed_difference =
          abs(object.speed - candidate.speed)

        direction_difference =
          angle_difference(
            object.direction,
            candidate.direction
          )

        speed_difference <=
          candidate.speed * config.speed_tolerance and
          direction_difference <= config.direction_tolerance
      end)
    end)
    |> Enum.max_by(&length/1)
  end

  defp median(values) do
    sorted = Enum.sort(values)
    count = length(sorted)
    middle = div(count, 2)

    if rem(count, 2) == 0 do
      (Enum.at(sorted, middle - 1) +
         Enum.at(sorted, middle)) / 2
    else
      Enum.at(sorted, middle)
    end
  end

  defp angle_difference(a, b) do
    difference = abs(a - b)
    wrapped = :math.fmod(difference, 360.0)

    min(wrapped, 360.0 - wrapped)
  end
end
