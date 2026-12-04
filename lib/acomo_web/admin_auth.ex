defmodule AcomoWeb.AdminAuth do
  @moduledoc """
  Acceso a la moderación con usuario y contraseña (HTTP Basic). Se configuran
  con ADMIN_USER y ADMIN_PASSWORD. Sin contraseña configurada, /admin no abre.
  """
  import Plug.Conn

  def init(opts), do: opts

  def call(conn, _opts) do
    config = Application.get_env(:acomo, :admin, [])

    case {config[:username], config[:password]} do
      {user, pass} when is_binary(user) and is_binary(pass) and pass != "" ->
        Plug.BasicAuth.basic_auth(conn, username: user, password: pass, realm: "Moderación")

      _ ->
        conn |> send_resp(503, "Moderación desactivada: falta ADMIN_PASSWORD") |> halt()
    end
  end
end
