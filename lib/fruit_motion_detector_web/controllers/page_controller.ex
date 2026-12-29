defmodule FruitMotionDetectorWeb.PageController do
  use FruitMotionDetectorWeb, :controller

  def home(conn, _params) do
    render(conn, :home)
  end
end
