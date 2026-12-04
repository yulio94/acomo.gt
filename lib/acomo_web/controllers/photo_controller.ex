defmodule AcomoWeb.PhotoController do
  @moduledoc "Sirve las fotos de evidencia, solo dentro de /admin."
  use AcomoWeb, :controller

  def show(conn, %{"name" => name}) do
    with path when is_binary(path) <- Acomo.Photos.path(name),
         true <- File.exists?(path) do
      conn
      |> put_resp_header("cache-control", "private, max-age=3600")
      |> put_resp_content_type(MIME.from_path(path))
      |> send_file(200, path)
    else
      _ -> send_resp(conn, 404, "No encontrada")
    end
  end
end
