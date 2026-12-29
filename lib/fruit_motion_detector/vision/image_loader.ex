defmodule FruitMotionDetector.Vision.ImageLoader do
  @moduledoc """
  Loads sequential image datasets for motion analysis.
  """

  @supported_extensions ~w(.jpg .jpeg .png .bmp .tif .tiff)

  def load_dataset(folder_path) do
    with {:ok, files} <- File.ls(folder_path) do
      images =
        files
        |> Enum.filter(&supported_image?/1)
        |> Enum.filter(fn file ->
          File.regular?(Path.join(folder_path, file))
        end)
        |> Enum.sort_by(&natural_sort_key/1)
        |> Enum.map(&Path.join(folder_path, &1))

      case images do
        [] -> {:error, :no_images_found}
        _ -> {:ok, images}
      end
    end
  end

  def read_image(image_path) do
    case Evision.imread(image_path) do
      %Evision.Mat{shape: {h, w, _}} = image
      when h > 0 and w > 0 ->
        {:ok, image}

      %Evision.Mat{shape: {h, w}} = image
      when h > 0 and w > 0 ->
        {:ok, image}

      _ ->
        {:error, {:invalid_image, image_path}}
    end
  rescue
    _ -> {:error, {:invalid_image, image_path}}
  end

  defp supported_image?(filename) do
    filename
    |> Path.extname()
    |> String.downcase()
    |> then(&(&1 in @supported_extensions))
  end

  defp natural_sort_key(filename) do
    filename
    |> String.downcase()
    |> String.split(~r/(\d+)/, include_captures: true)
    |> Enum.map(fn part ->
      case Integer.parse(part) do
        {number, ""} -> {0, number}
        _ -> {1, part}
      end
    end)
  end
end
