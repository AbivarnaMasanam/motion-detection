defmodule FruitMotionDetector.Vision.Preprocessor do
  alias FruitMotionDetector.DetectionConfig
  alias Evision, as: CV

  def process(image, %DetectionConfig{} = config) do
    gray =
      CV.cvtColor(
        image,
        CV.Constant.cv_COLOR_BGR2GRAY()
      )

    blurred =
      CV.gaussianBlur(
        gray,
        {config.blur_size, config.blur_size},
        0
      )

    {_threshold, binary} =
      CV.threshold(
        blurred,
        config.threshold,
        255,
        CV.Constant.cv_THRESH_BINARY()
      )

    kernel =
      CV.getStructuringElement(
        CV.Constant.cv_MORPH_ELLIPSE(),
        {3, 3}
      )

    cleaned =
      CV.morphologyEx(
        binary,
        CV.Constant.cv_MORPH_CLOSE(),
        kernel
      )

    %{
      original: image,
      gray: gray,
      blurred: blurred,
      binary: binary,
      mask: cleaned
    }
  end
end
