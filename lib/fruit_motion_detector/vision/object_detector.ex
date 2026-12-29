defmodule FruitMotionDetector.Vision.ObjectDetector do
  alias FruitMotionDetector.DetectionConfig
  alias Evision, as: CV

  def detect(mask, %DetectionConfig{} = config) do
    {height, width} = mask.shape

    {contours, _hierarchy} =
      CV.findContours(
        mask,
        CV.Constant.cv_RETR_EXTERNAL(),
        CV.Constant.cv_CHAIN_APPROX_SIMPLE()
      )

    contours
    |> Enum.map(fn contour ->
      area = CV.contourArea(contour)
      {x, y, w, h} = CV.boundingRect(contour)

      %{
        bbox: {x, y, w, h},
        centroid: {x + w / 2, y + h / 2},
        area: area,
        width: w,
        height: h
      }
    end)
    |> Enum.filter(fn object ->
      valid_area?(object, config) and
        inside_conveyor?(object, width, height, config)
    end)
  end

  defp valid_area?(object, config) do
    object.area >= config.min_object_area and
      object.area <= config.max_object_area
  end

  defp inside_conveyor?(object, width, height, config) do
    {x, y, w, h} = object.bbox

    x >= config.left_margin and
      y >= config.top_margin and
      x + w <= width - config.right_margin and
      y + h <= height - config.bottom_margin
  end
end
