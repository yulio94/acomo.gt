defmodule Acomo.Fixtures do
  alias Acomo.Repo
  alias Acomo.Prices.{Report, Station}

  def station_fixture(attrs \\ %{}) do
    {:ok, station} =
      attrs
      |> Enum.into(%{name: "Gasolinera Prueba", municipio: "Escuintla", lat: 14.30, lng: -90.78})
      |> Acomo.Prices.create_station()

    station
  end

  @doc "Inserta un reporte directo (sin límites), con antigüedad en días."
  def report_fixture(%Station{id: id}, product, price, days_ago \\ 0, attrs \\ %{}) do
    Repo.insert!(
      struct(
        %Report{
          station_id: id,
          product: product,
          price: Decimal.new(price),
          reporter_hash: "fixture",
          inserted_at:
            DateTime.utc_now() |> DateTime.add(-days_ago * 86_400) |> DateTime.truncate(:second)
        },
        attrs
      )
    )
  end
end
