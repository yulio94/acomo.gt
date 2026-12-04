defmodule AcomoWeb.PageController do
  use AcomoWeb, :controller

  def home(conn, _params) do
    render(conn, :home)
  end
end
