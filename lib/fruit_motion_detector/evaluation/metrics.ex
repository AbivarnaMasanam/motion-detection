defmodule FruitMotionDetector.Evaluation.Metrics do
  # Calculate metrics for two aligned count lists
  def calculate(actual, predicted)
      when is_list(actual) and is_list(predicted) do
    cond do
      Enum.empty?(actual) ->
        {:error, :empty_evaluation_data}

      length(actual) != length(predicted) ->
        {:error, :length_mismatch}

      not valid_counts?(actual) or
          not valid_counts?(predicted) ->
        {:error, :invalid_counts}

      true ->
        calculate_metrics(actual, predicted)
    end
  end

  defp calculate_metrics(actual, predicted) do
    pairs = Enum.zip(actual, predicted)

    errors =
      Enum.map(pairs, fn {a, p} ->
        abs(a - p)
      end)

    squared_errors =
      Enum.map(errors, fn error ->
        error * error
      end)

    frame_count = length(pairs)

    total_actual = Enum.sum(actual)
    total_predicted = Enum.sum(predicted)
    total_error = Enum.sum(errors)

    exact_matches =
      Enum.count(pairs, fn {a, p} ->
        a == p
      end)

    overcount =
      Enum.reduce(pairs, 0, fn {a, p}, acc ->
        acc + max(p - a, 0)
      end)

    undercount =
      Enum.reduce(pairs, 0, fn {a, p}, acc ->
        acc + max(a - p, 0)
      end)

    mae = total_error / frame_count

    rmse =
      :math.sqrt(Enum.sum(squared_errors) / frame_count)

    exact_match_rate =
      exact_matches / frame_count * 100

    count_accuracy =
      cond do
        total_actual == 0 and total_predicted == 0 ->
          100.0

        total_actual == 0 ->
          0.0

        true ->
          max(
            0.0,
            (1 - total_error / total_actual) * 100
          )
      end

    {:ok,
     %{
       evaluated_frames: frame_count,
       total_actual: total_actual,
       total_predicted: total_predicted,
       total_absolute_error: total_error,
       mean_absolute_error: mae,
       root_mean_square_error: rmse,
       maximum_error: Enum.max(errors),
       exact_matches: exact_matches,
       exact_match_rate: exact_match_rate,
       count_accuracy: count_accuracy,
       overcount: overcount,
       undercount: undercount
     }}
  end

  # Calculate percentage of unknown detections
  def unknown_rate(unknown_count, total_count)
      when is_integer(unknown_count) and
             is_integer(total_count) and
             unknown_count >= 0 and
             total_count >= unknown_count do
    if total_count == 0 do
      0.0
    else
      unknown_count / total_count * 100
    end
  end

  # Calculate percentage of ground truth frames evaluated
  def coverage(matched_frames, ground_truth_frames)
      when is_integer(matched_frames) and
             is_integer(ground_truth_frames) and
             matched_frames >= 0 and
             ground_truth_frames >= matched_frames do
    if ground_truth_frames == 0 do
      0.0
    else
      matched_frames / ground_truth_frames * 100
    end
  end

  defp valid_counts?(counts) do
    Enum.all?(counts, fn count ->
      is_integer(count) and count >= 0
    end)
  end
end
