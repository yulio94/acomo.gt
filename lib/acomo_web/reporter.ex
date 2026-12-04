defmodule AcomoWeb.Reporter do
  @moduledoc """
  Identifica a quien reporta sin guardar datos personales: un HMAC de su IP y
  la fecha. Sirve solo para frenar spam (límite de reportes por hora). Cambia
  cada día y no se puede revertir a la IP.
  """

  import Phoenix.LiveView, only: [connected?: 1, get_connect_info: 2]

  def hash(socket) do
    if connected?(socket) do
      ip = client_ip(socket)
      secret = AcomoWeb.Endpoint.config(:secret_key_base)

      :crypto.mac(:hmac, :sha256, secret, "#{ip}|#{Date.utc_today()}")
      |> Base.encode16(case: :lower)
      |> binary_part(0, 32)
    end
  end

  # Detrás de un proxy (Fly, Render, Cloudflare...) la IP real viene en un
  # header. Solo se confía en los headers configurados en :client_ip_headers.
  defp client_ip(socket) do
    headers = Application.get_env(:acomo, :client_ip_headers, [])
    x_headers = get_connect_info(socket, :x_headers) || []

    from_header =
      Enum.find_value(headers, fn name ->
        case List.keyfind(x_headers, name, 0) do
          {_, value} -> value |> String.split(",") |> hd() |> String.trim()
          nil -> nil
        end
      end)

    from_header ||
      case get_connect_info(socket, :peer_data) do
        %{address: address} -> address |> :inet.ntoa() |> to_string()
        _ -> "desconocida"
      end
  end
end
