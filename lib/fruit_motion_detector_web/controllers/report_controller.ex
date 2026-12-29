defmodule FruitMotionDetectorWeb.ReportController do
  use FruitMotionDetectorWeb, :controller

  alias FruitMotionDetector.Reporting.CSVLogger

  def download(conn, %{"filename" => filename}) do
    valid_filename =
      Regex.match?(
        ~r/\A[a-zA-Z0-9_-]+\.csv\z/,
        filename
      )

    report =
      if valid_filename do
        Enum.find(
          CSVLogger.list_reports(),
          fn path ->
            Path.basename(path) == filename
          end
        )
      else
        nil
      end

    case report do
      nil ->
        conn
        |> put_status(:not_found)
        |> text("Report not found")

      path ->
        send_download(
          conn,
          {:file, Path.expand(path)},
          filename: filename,
          content_type: "text/csv"
        )
    end
  end
end
