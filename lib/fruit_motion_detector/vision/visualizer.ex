defmodule FruitMotionDetector.Vision.Visualizer do
  alias Evision, as: CV

  # OpenCV uses BGR colour format.
  @blue {255, 0, 0}
  @white {255, 255, 255}

  def draw_objects(image, objects) do
    annotated =
      Enum.reduce(objects, image, fn object, frame ->
        {x, y, w, h} = object.bbox
        {cx, cy} = object.centroid

        frame
        |> CV.rectangle(
          {x, y},
          {x + w, y + h},
          @blue,
          thickness: 2
        )
        |> CV.circle(
          {round(cx), round(cy)},
          3,
          @white,
          thickness: -1
        )
      end)

    CV.putText(
      annotated,
      "Detected Objects: #{length(objects)}",
      {15, 25},
      CV.Constant.cv_FONT_HERSHEY_SIMPLEX(),
      0.7,
      @white,
      thickness: 2
    )
  end

  def draw_motion(image, objects) do
    green = {0, 255, 0}
    red = {0, 0, 255}
    yellow = {0, 255, 255}

    annotated =
      Enum.reduce(objects, image, fn object, frame ->
        {x, y, w, h} = object.bbox

        color =
          case object.status do
            :normal -> green
            :abnormal -> red
            :unknown -> yellow
          end

        speed_text =
          if is_number(object.speed) do
            "#{Float.round(object.speed * 1.0, 1)} px/f"
          else
            "N/A"
          end

        label = "#{object.reason} | #{speed_text}"

        frame
        |> CV.rectangle(
          {x, y},
          {x + w, y + h},
          color,
          thickness: 2
        )
        |> CV.putText(
          label,
          {x, max(y - 8, 15)},
          CV.Constant.cv_FONT_HERSHEY_SIMPLEX(),
          0.4,
          color,
          thickness: 1
        )
      end)

    counts =
      FruitMotionDetector.Motion.Classifier.count(objects)

    annotated
    |> CV.putText(
      "Normal: #{counts.normal}",
      {15, 25},
      CV.Constant.cv_FONT_HERSHEY_SIMPLEX(),
      0.7,
      green,
      thickness: 2
    )
    |> CV.putText(
      "Foreign: #{counts.abnormal}",
      {250, 25},
      CV.Constant.cv_FONT_HERSHEY_SIMPLEX(),
      0.7,
      red,
      thickness: 2
    )
    |> CV.putText(
      "Unknown: #{counts.unknown}",
      {500, 25},
      CV.Constant.cv_FONT_HERSHEY_SIMPLEX(),
      0.7,
      yellow,
      thickness: 2
    )
  end
end
