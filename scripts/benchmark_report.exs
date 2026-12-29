alias FruitMotionDetector.Benchmarking.Benchmark

format = fn
  nil ->
    "N/A"

  value when is_number(value) ->
    :erlang.float_to_binary(value / 1, decimals: 2)

  value ->
    to_string(value)
end

case System.argv() do
  [report_path | args] ->
    expected_frames =
      case args do
        [value] -> String.to_integer(value)
        [] -> 120
      end

    case Benchmark.analyze(report_path, expected_frames) do
      {:ok, result} ->
        IO.puts("""

        =============================================
                 PERFORMANCE BENCHMARK
        =============================================

        Dataset             : #{result.dataset}
        Expected Frames     : #{result.expected_frames}
        Processed Frames    : #{result.processed_frames}
        Completion Rate     : #{format.(result.completion_rate)}%

        PLAYBACK PERFORMANCE
        ---------------------------------------------
        Target FPS          : #{format.(result.target_fps)}
        Actual Streaming FPS: #{format.(result.actual_streaming_fps)}
        FPS Achievement     : #{format.(result.fps_achievement)}%
        Elapsed Time        : #{format.(result.elapsed_seconds)} seconds

        DETECTION PERFORMANCE
        ---------------------------------------------
        Engine FPS          : #{format.(result.engine_fps)}
        Average Latency     : #{format.(result.average_processing_time_ms)} ms
        Minimum Latency     : #{format.(result.minimum_processing_time_ms)} ms
        Maximum Latency     : #{format.(result.maximum_processing_time_ms)} ms
        P95 Latency         : #{format.(result.p95_processing_time_ms)} ms

        =============================================
        """)

        File.mkdir_p!("benchmark_results")

        filename =
          Path.basename(report_path, ".csv") <>
            "_benchmark.json"

        output_path =
          Path.join("benchmark_results", filename)

        File.write!(
          output_path,
          Jason.encode!(result, pretty: true)
        )

        IO.puts("Benchmark saved: #{output_path}")

      {:error, reason} ->
        IO.puts("Benchmark failed: #{inspect(reason)}")
        System.halt(1)
    end

  _ ->
    IO.puts("""
    Usage:
    mix run scripts/benchmark_report.exs <report.csv> [expected_frames]
    """)

    System.halt(1)
end
