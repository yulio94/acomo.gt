defmodule Acomo.Prices do
  @moduledoc """
  Gasolineras, reportes de precios y los cálculos que se muestran en la página.

  Reglas del MVP:

    * El precio actual de una gasolinera es el último reporte publicado de los
      últimos #{7} días. Si no hay, se muestra "Sin datos".
    * "Subió esta semana" compara ese precio con el último reporte de la
      semana anterior (de 7 a 14 días atrás).
    * Un reporte se publica de inmediato; la moderación lo puede ocultar.
  """

  import Ecto.Query

  alias Acomo.Repo
  alias Acomo.Prices.{Report, Station}

  @current_days 7
  @topic "precios"

  # Límites contra spam, por persona (hash de IP + día).
  @max_reports_per_hour 12
  @duplicate_window_minutes 30

  def subscribe, do: Phoenix.PubSub.subscribe(Acomo.PubSub, @topic)

  ## Gasolineras

  def list_stations(opts \\ []) do
    Station
    |> then(fn q -> if opts[:all], do: q, else: where(q, active: true) end)
    |> order_by([s], asc: s.municipio, asc: s.name)
    |> Repo.all()
  end

  @doc "Gasolineras activas ordenadas por distancia a un punto (usa PostGIS)."
  def stations_near(lat, lng) when is_number(lat) and is_number(lng) do
    from(s in Station,
      where: s.active,
      select_merge: %{
        distance_m:
          fragment(
            "ST_Distance(ST_SetSRID(ST_MakePoint(?, ?), 4326)::geography, ST_SetSRID(ST_MakePoint(?, ?), 4326)::geography)",
            s.lng,
            s.lat,
            ^lng,
            ^lat
          )
      },
      order_by:
        fragment(
          "ST_SetSRID(ST_MakePoint(?, ?), 4326)::geography <-> ST_SetSRID(ST_MakePoint(?, ?), 4326)::geography",
          s.lng,
          s.lat,
          ^lng,
          ^lat
        )
    )
    |> Repo.all()
  end

  def get_station!(id), do: Repo.get!(Station, id)
  def get_station(id), do: Repo.get(Station, id)

  def change_station(%Station{} = station, attrs \\ %{}), do: Station.changeset(station, attrs)

  def create_station(attrs), do: %Station{} |> Station.changeset(attrs) |> Repo.insert()

  def update_station(%Station{} = station, attrs),
    do: station |> Station.changeset(attrs) |> Repo.update()

  ## Reportes

  def change_report(%Report{} = report \\ %Report{}, attrs \\ %{}),
    do: Report.changeset(report, attrs)

  @doc """
  Crea un reporte. `reporter_hash` identifica a quien reporta sin guardar su IP.

  Devuelve `{:ok, report}`, `{:error, %Ecto.Changeset{}}`, `{:error, :rate_limited}`
  o `{:error, :duplicate}`.
  """
  def create_report(attrs, reporter_hash, photo_path \\ nil) do
    changeset =
      %Report{reporter_hash: reporter_hash, photo_path: photo_path}
      |> Report.changeset(attrs)
      |> Ecto.Changeset.validate_change(:station_id, fn :station_id, id ->
        case get_station(id) do
          %Station{active: true} -> []
          _ -> [station_id: "esa gasolinera no está registrada"]
        end
      end)

    cond do
      not changeset.valid? ->
        {:error, %{changeset | action: :insert}}

      recent_count(reporter_hash, minutes: 60) >= @max_reports_per_hour ->
        {:error, :rate_limited}

      duplicate?(changeset, reporter_hash) ->
        {:error, :duplicate}

      true ->
        with {:ok, report} <- Repo.insert(changeset) do
          report = Repo.preload(report, :station)
          Phoenix.PubSub.broadcast(Acomo.PubSub, @topic, {:new_report, report})
          {:ok, report}
        end
    end
  end

  defp recent_count(hash, minutes: minutes) do
    since = ago(minutes * 60)

    Repo.aggregate(
      from(r in Report, where: r.reporter_hash == ^hash and r.inserted_at >= ^since),
      :count
    )
  end

  defp duplicate?(changeset, hash) do
    since = ago(@duplicate_window_minutes * 60)
    station_id = Ecto.Changeset.get_field(changeset, :station_id)
    product = Ecto.Changeset.get_field(changeset, :product)

    Repo.exists?(
      from r in Report,
        where:
          r.reporter_hash == ^hash and r.station_id == ^station_id and r.product == ^product and
            r.inserted_at >= ^since
    )
  end

  @doc "Último reporte publicado de una gasolinera y producto."
  def last_report(station_id, product) do
    Repo.one(
      from r in Report,
        where: r.station_id == ^station_id and r.product == ^product and r.status == "publicado",
        order_by: [desc: r.inserted_at, desc: r.id],
        limit: 1
    )
  end

  ## Precios actuales

  @doc """
  Una fila por gasolinera activa con su precio actual del producto:

      %{station: %Station{}, price: Decimal | nil, reported_at: DateTime | nil,
        reports: integer, prev_price: Decimal | nil, delta: Decimal | nil}
  """
  def current_prices(product) do
    now = DateTime.utc_now()
    cutoff = DateTime.add(now, -@current_days * 86_400)
    since = DateTime.add(now, -2 * @current_days * 86_400)

    by_station =
      from(r in Report,
        where: r.product == ^product and r.status == "publicado" and r.inserted_at >= ^since,
        order_by: [desc: r.inserted_at, desc: r.id],
        select: %{station_id: r.station_id, price: r.price, inserted_at: r.inserted_at}
      )
      |> Repo.all()
      |> Enum.group_by(& &1.station_id)

    for station <- list_stations() do
      {recent, older} =
        by_station
        |> Map.get(station.id, [])
        |> Enum.split_with(&(DateTime.compare(&1.inserted_at, cutoff) != :lt))

      current = List.first(recent)
      prev = List.first(older)

      %{
        station: station,
        price: current && current.price,
        reported_at: current && current.inserted_at,
        reports: length(recent),
        prev_price: prev && prev.price,
        delta: current && prev && Decimal.sub(current.price, prev.price)
      }
    end
  end

  @doc "Gasolineras con precio, de más barata a más cara."
  def ranking(rows) do
    rows
    |> Enum.filter(& &1.price)
    |> Enum.sort_by(&{&1.price, &1.station.name}, fn {a, n1}, {b, n2} ->
      case Decimal.compare(a, b) do
        :lt -> true
        :gt -> false
        :eq -> n1 <= n2
      end
    end)
  end

  @doc "Promedio actual y cambio contra la semana pasada."
  def summary(rows) do
    now = average(Enum.map(rows, & &1.price))
    prev = average(Enum.map(rows, & &1.prev_price))

    %{
      average: now,
      change: now && prev && Decimal.sub(now, prev),
      stations_with_price: Enum.count(rows, & &1.price),
      stations: length(rows)
    }
  end

  defp average(values) do
    case Enum.reject(values, &is_nil/1) do
      [] ->
        nil

      vs ->
        vs |> Enum.reduce(&Decimal.add/2) |> Decimal.div(length(vs)) |> Decimal.round(2)
    end
  end

  @doc "Promedio actual por municipio (solo municipios con datos), de más caro a más barato."
  def by_municipio(rows) do
    rows
    |> Enum.filter(& &1.price)
    |> Enum.group_by(& &1.station.municipio)
    |> Enum.map(fn {m, rs} -> %{municipio: m, average: average(Enum.map(rs, & &1.price))} end)
    |> Enum.sort_by(& &1.average, {:desc, Decimal})
  end

  @doc """
  Promedio semanal de los reportes publicados de las últimas `weeks` semanas.
  Devuelve `[%{week_start: Date, week: integer, average: Decimal, reports: integer}]`.
  """
  def weekly_series(product, weeks \\ 8) do
    since = ago(weeks * 7 * 86_400)

    from(r in Report,
      where: r.product == ^product and r.status == "publicado" and r.inserted_at >= ^since,
      group_by: fragment("date_trunc('week', ?)", r.inserted_at),
      order_by: fragment("date_trunc('week', ?)", r.inserted_at),
      select: %{
        week_start: fragment("date_trunc('week', ?)::date", r.inserted_at),
        average: fragment("round(avg(?), 2)", r.price),
        reports: count(r.id)
      }
    )
    |> Repo.all()
    |> Enum.map(fn row ->
      {_, week} = :calendar.iso_week_number(Date.to_erl(row.week_start))
      Map.put(row, :week, week)
    end)
  end

  ## Moderación

  def list_reports(filter \\ "todos", limit \\ 200) do
    Report
    |> filter_reports(filter)
    |> order_by([r], desc: r.inserted_at, desc: r.id)
    |> limit(^limit)
    |> preload(:station)
    |> Repo.all()
  end

  defp filter_reports(q, "con_foto"), do: where(q, [r], not is_nil(r.photo_path))
  defp filter_reports(q, "ocultos"), do: where(q, status: "oculto")
  defp filter_reports(q, _), do: q

  def get_report!(id), do: Repo.get!(Report, id) |> Repo.preload(:station)

  def set_report_status(%Report{} = report, status) do
    with {:ok, report} <- report |> Report.status_changeset(status) |> Repo.update() do
      Phoenix.PubSub.broadcast(Acomo.PubSub, @topic, {:report_status, report})
      {:ok, report}
    end
  end

  @doc """
  Mediana del precio actual por producto. La moderación la usa para marcar
  reportes atípicos (más de 15 % lejos de la mediana).
  """
  def medians do
    Map.new(Acomo.Products.ids(), fn p ->
      prices = p |> current_prices() |> Enum.map(& &1.price) |> Enum.reject(&is_nil/1)
      {p, median(prices)}
    end)
  end

  def outlier?(%Report{price: price, product: product}, medians) do
    case medians[product] do
      nil ->
        false

      med ->
        diff = price |> Decimal.sub(med) |> Decimal.abs() |> Decimal.div(med)
        Decimal.gt?(diff, Decimal.new("0.15"))
    end
  end

  defp median([]), do: nil

  defp median(values) do
    sorted = Enum.sort(values, Decimal)
    n = length(sorted)

    if rem(n, 2) == 1 do
      Enum.at(sorted, div(n, 2))
    else
      Decimal.add(Enum.at(sorted, div(n, 2) - 1), Enum.at(sorted, div(n, 2))) |> Decimal.div(2)
    end
  end

  defp ago(seconds), do: DateTime.add(DateTime.utc_now(), -seconds)
end
