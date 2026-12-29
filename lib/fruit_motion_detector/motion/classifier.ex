defmodule FruitMotionDetector.Motion.Classifier do
  alias FruitMotionDetector.DetectionConfig
  alias FruitMotionDetector.Motion.ErraticDetector

  def classify_all(objects, %DetectionConfig{} = config) do
    Enum.map(objects, &classify(&1, config))
  end

  def classify(%{motion_status: :unknown} = object, _config) do
    Map.merge(object, %{
      status: :unknown,
      reason: "Insufficient motion data"
    })
  end

  def classify(object, %DetectionConfig{} = config) do
    min_speed =
      config.expected_speed * (1 - config.speed_tolerance)

    max_speed =
      config.expected_speed * (1 + config.speed_tolerance)

    cond do
      object.speed <= config.stationary_threshold ->
        result(object, :abnormal, "Stationary")

      ErraticDetector.erratic?(object, config) ->
        result(object, :abnormal, "Erratic motion")

      angle_difference(
        object.direction,
        config.expected_direction
      ) > config.direction_tolerance ->
        result(object, :abnormal, "Wrong direction")

      object.speed < min_speed ->
        result(object, :abnormal, "Too slow")

      object.speed > max_speed ->
        result(object, :abnormal, "Too fast")

      true ->
        result(object, :normal, "Normal")
    end
  end

  def count(objects) do
    %{
      total: length(objects),
      normal: Enum.count(objects, &(&1.status == :normal)),
      abnormal: Enum.count(objects, &(&1.status == :abnormal)),
      unknown: Enum.count(objects, &(&1.status == :unknown))
    }
  end

  defp result(object, status, reason) do
    Map.merge(object, %{
      status: status,
      reason: reason
    })
  end

  defp angle_difference(a, b) do
    difference = abs(a - b)
    wrapped = :math.fmod(difference, 360.0)

    min(wrapped, 360.0 - wrapped)
  end
end
