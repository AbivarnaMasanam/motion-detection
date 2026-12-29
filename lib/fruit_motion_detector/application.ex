defmodule FruitMotionDetector.Application do
  # See https://elixir.hexdocs.pm/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      FruitMotionDetectorWeb.Telemetry,
      {DNSCluster,
       query: Application.get_env(:fruit_motion_detector, :dns_cluster_query) || :ignore},
      {Phoenix.PubSub, name: FruitMotionDetector.PubSub},
      # Start a worker by calling: FruitMotionDetector.Worker.start_link(arg)
      # {FruitMotionDetector.Worker, arg},
      # Start to serve requests, typically the last entry
      FruitMotionDetector.Streaming.StreamManager,
      FruitMotionDetectorWeb.Endpoint
    ]

    # See https://elixir.hexdocs.pm/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: FruitMotionDetector.Supervisor]
    Supervisor.start_link(children, opts)
  end

  # Tell Phoenix to update the endpoint configuration
  # whenever the application is updated.
  @impl true
  def config_change(changed, _new, removed) do
    FruitMotionDetectorWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
