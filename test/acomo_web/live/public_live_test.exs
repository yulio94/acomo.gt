defmodule AcomoWeb.PublicLiveTest do
  use AcomoWeb.ConnCase, async: true

  import Phoenix.LiveViewTest
  import Acomo.Fixtures

  test "la página principal muestra la gasolinera más barata", %{conn: conn} do
    s = station_fixture(%{name: "Gasolinera El Cruce"})
    report_fixture(s, "super", "31.95", 0)

    {:ok, _view, html} = live(conn, ~p"/")
    assert html =~ "Gasolinera El Cruce"
    assert html =~ "Q31.95"
  end

  test "reportar un precio", %{conn: conn} do
    s = station_fixture(%{name: "Gasolinera El Cruce"})

    {:ok, view, _html} = live(conn, ~p"/reportar?producto=diesel&estacion=#{s.id}")

    html =
      view
      |> form("#reporte-form", report: %{price: "Q29,85"})
      |> render_submit()

    assert html =~ "¡Gracias! Ya quedó."
    assert html =~ "Diésel a Q29.85"
    assert [%{product: "diesel"}] = Acomo.Prices.list_reports()
  end

  test "dónde está más barato y resumen semanal cargan", %{conn: conn} do
    s = station_fixture()
    report_fixture(s, "gas25", "150", 0)
    report_fixture(s, "gas25", "145", 8)

    {:ok, _view, html} = live(conn, ~p"/barato?producto=gas25")
    assert html =~ "Q150.00"

    {:ok, _view, html} = live(conn, ~p"/semanal?producto=gas25")
    assert html =~ "Descargar imagen"
  end

  test "la moderación pide contraseña", %{conn: conn} do
    assert conn |> get(~p"/admin") |> response(401)

    conn =
      conn
      |> put_req_header("authorization", Plug.BasicAuth.encode_basic_auth("admin", "secreto"))
      |> get(~p"/admin")

    assert html_response(conn, 200) =~ "Reportes"
  end
end
