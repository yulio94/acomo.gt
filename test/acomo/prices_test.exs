defmodule Acomo.PricesTest do
  use Acomo.DataCase, async: true

  import Acomo.Fixtures
  alias Acomo.Prices

  describe "create_report/3" do
    test "guarda un reporte válido y acepta coma decimal" do
      s = station_fixture()

      assert {:ok, report} =
               Prices.create_report(%{station_id: s.id, product: "super", price: "32.79"}, "h1")

      assert report.status == "publicado"
      assert Decimal.equal?(report.price, "32.79")
    end

    test "rechaza precios fuera de rango y productos desconocidos" do
      s = station_fixture()

      assert {:error, cs} =
               Prices.create_report(%{station_id: s.id, product: "super", price: "3.29"}, "h1")

      assert %{price: [_]} = errors_on(cs)

      assert {:error, cs} =
               Prices.create_report(%{station_id: s.id, product: "leche", price: "10"}, "h1")

      assert %{product: [_]} = errors_on(cs)
    end

    test "rechaza gasolineras inactivas" do
      s = station_fixture(%{active: false})

      assert {:error, cs} =
               Prices.create_report(%{station_id: s.id, product: "super", price: "32"}, "h1")

      assert %{station_id: [_]} = errors_on(cs)
    end

    test "frena reportes duplicados y el exceso por hora" do
      s = station_fixture()
      attrs = %{station_id: s.id, product: "super", price: "32"}

      assert {:ok, _} = Prices.create_report(attrs, "h2")
      assert {:error, :duplicate} = Prices.create_report(attrs, "h2")
      assert {:ok, _} = Prices.create_report(attrs, "otra-persona")

      for _ <- 1..11, do: report_fixture(s, "diesel", "29", 0, %{reporter_hash: "h3"})
      assert {:ok, _} = Prices.create_report(attrs, "h3")
      assert {:error, :rate_limited} = Prices.create_report(%{attrs | product: "regular"}, "h3")
    end
  end

  describe "precios actuales" do
    test "usa el último reporte de 7 días y calcula el cambio contra la semana anterior" do
      a = station_fixture(%{name: "A"})
      b = station_fixture(%{name: "B"})
      c = station_fixture(%{name: "C"})

      report_fixture(a, "super", "32.00", 10)
      report_fixture(a, "super", "32.50", 2)
      report_fixture(a, "super", "33.00", 1)
      report_fixture(b, "super", "31.90", 1)
      # C solo tiene un reporte viejo: queda sin datos.
      report_fixture(c, "super", "30.00", 9)

      rows = Prices.current_prices("super")
      by_name = Map.new(rows, &{&1.station.name, &1})

      assert Decimal.equal?(by_name["A"].price, "33.00")
      assert by_name["A"].reports == 2
      assert Decimal.equal?(by_name["A"].delta, "1.00")
      assert by_name["C"].price == nil

      assert [%{station: %{name: "B"}}, %{station: %{name: "A"}}] = Prices.ranking(rows)

      summary = Prices.summary(rows)
      assert Decimal.equal?(summary.average, "32.45")
      assert summary.stations_with_price == 2
    end

    test "los reportes ocultos no cuentan" do
      s = station_fixture()
      report_fixture(s, "super", "32.00", 1)
      r = report_fixture(s, "super", "99.00", 0)
      {:ok, _} = Prices.set_report_status(r, "oculto")

      [row] = Prices.current_prices("super")
      assert Decimal.equal?(row.price, "32.00")
    end

    test "ordena gasolineras por distancia con PostGIS" do
      station_fixture(%{name: "Lejos", municipio: "Iztapa", lat: 13.93, lng: -90.71})
      station_fixture(%{name: "Cerca", lat: 14.30, lng: -90.78})

      assert [%{name: "Cerca", distance_m: d}, %{name: "Lejos"}] =
               Prices.stations_near(14.301, -90.781)

      assert d < 500
    end

    test "marca atípicos contra la mediana" do
      s = station_fixture()
      report_fixture(s, "super", "32.00", 1)
      medians = Prices.medians()

      assert Prices.outlier?(
               %Acomo.Prices.Report{product: "super", price: Decimal.new("45")},
               medians
             )

      refute Prices.outlier?(
               %Acomo.Prices.Report{product: "super", price: Decimal.new("33")},
               medians
             )
    end
  end
end
