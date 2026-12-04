defmodule AcomoWeb.PriceComponents do
  @moduledoc "Piezas de interfaz compartidas entre pantallas."
  use AcomoWeb, :html

  import AcomoWeb.Format
  alias Acomo.Products

  @doc "Botones de producto (Súper, Regular, Diésel, Gas 25 lb) como enlaces con patch."
  attr :selected, :string, required: true
  attr :path, :string, required: true
  attr :class, :string, default: nil

  def product_tabs(assigns) do
    assigns = assign(assigns, :products, Products.all())

    ~H"""
    <nav aria-label="Producto" class={["flex gap-2 overflow-x-auto", @class]}>
      <.link
        :for={p <- @products}
        patch={"#{@path}?producto=#{p.id}"}
        aria-current={p.id == @selected && "page"}
        class={[
          "flex h-10 shrink-0 items-center rounded-full px-4 text-sm whitespace-nowrap",
          if(p.id == @selected,
            do: "bg-ink font-semibold text-white",
            else: "border border-line-2 bg-white font-medium text-ink hover:border-ink-2"
          )
        ]}
      >
        {p.label}
      </.link>
    </nav>
    """
  end

  @doc "Una fila del ranking de precios."
  attr :row, :map, required: true
  attr :pos, :integer, required: true
  attr :compact, :boolean, default: false

  def ranking_row(assigns) do
    ~H"""
    <li class={[
      "flex items-center gap-3 rounded-[14px]",
      if(@compact, do: "py-1", else: "border border-line px-3 py-[11px]")
    ]}>
      <span class={[
        "flex size-7 shrink-0 items-center justify-center rounded-full font-display text-[13px] font-bold",
        if(@pos == 1, do: "bg-cheap text-white", else: "bg-[#EEF2F5] text-ink-2")
      ]}>
        {@pos}
      </span>
      <span class="flex min-w-0 flex-1 flex-col gap-0.5">
        <span class="truncate text-[15px] font-semibold">{@row.station.name}</span>
        <span class="truncate text-xs text-muted">
          {@row.station.municipio} · {people(@row.reports)} · {ago(@row.reported_at)}
        </span>
      </span>
      <span class="flex flex-col items-end gap-px">
        <span class={[
          "font-display text-xl font-bold",
          if(@pos == 1, do: "text-cheap", else: "text-ink")
        ]}>
          {q(@row.price)}
        </span>
        <span
          :if={!@compact && @row.delta}
          class={["text-[11px] font-semibold", delta_class(@row.delta)]}
        >
          {delta(@row.delta)}
        </span>
      </span>
    </li>
    """
  end

  def delta_class(d) do
    case delta_dir(d) do
      :up -> "text-brand-dark"
      :down -> "text-cheap"
      _ -> "text-muted"
    end
  end

  @doc """
  Gráfica de línea del promedio semanal (estilo para fondo oscuro).
  `series` viene de `Acomo.Prices.weekly_series/2`.
  """
  attr :series, :list, required: true
  attr :class, :string, default: nil

  def weekly_chart(assigns) do
    assigns = assign(assigns, :chart, chart_geometry(assigns.series, 476, 214))

    ~H"""
    <svg
      :if={@chart}
      viewBox="0 0 476 214"
      role="img"
      aria-label={@chart.label}
      class={["h-auto w-full", @class]}
    >
      <g stroke="#2C3D4C" stroke-width="1">
        <line :for={g <- @chart.grid} x1="40" y1={g.y} x2="476" y2={g.y} />
      </g>
      <g fill="#8C9BA8" font-family="Inter, sans-serif" font-size="11">
        <text :for={g <- @chart.grid} x="0" y={g.y + 4}>{g.label}</text>
        <text :for={x <- @chart.xlabels} x={x.x} y="210" text-anchor="middle">{x.label}</text>
      </g>
      <path d={@chart.area} fill="#F4A261" fill-opacity="0.14" />
      <path
        d={@chart.line}
        fill="none"
        stroke="#F4A261"
        stroke-width="3.5"
        stroke-linejoin="round"
        stroke-linecap="round"
      />
      <circle
        cx={@chart.first.x}
        cy={@chart.first.y}
        r="5"
        fill="#13212E"
        stroke="#F4A261"
        stroke-width="3"
      />
      <circle cx={@chart.last.x} cy={@chart.last.y} r="6" fill="#F4A261" />
      <text
        x={@chart.first.x + 12}
        y={min(@chart.first.y + 22, 186)}
        fill="#B7C3CD"
        font-family="Inter, sans-serif"
        font-size="12"
        font-weight="600"
      >
        {q(@chart.first.value)}
      </text>
      <text
        x={@chart.last.x - 8}
        y={max(@chart.last.y - 11, 14)}
        fill="#FFFFFF"
        font-family="Space Grotesk, sans-serif"
        font-size="16"
        font-weight="700"
        text-anchor="end"
      >
        {q(@chart.last.value)}
      </text>
    </svg>
    <p :if={!@chart} class="text-sm text-night-muted">
      Todavía no hay suficientes reportes para armar la gráfica. Hacen falta al menos dos semanas con datos.
    </p>
    """
  end

  @doc false
  # Calcula coordenadas para la gráfica. Devuelve nil si hay menos de 2 puntos.
  def chart_geometry(series, width, height) when length(series) >= 2 do
    left = 40
    right = width - 16
    top = 8
    bottom = height - 24

    values = Enum.map(series, &Decimal.to_float(&1.average))
    lo = Float.floor(Enum.min(values))
    hi = Float.ceil(Enum.max(values))
    hi = if hi - lo < 1, do: lo + 1, else: hi

    y = fn v -> Float.round(bottom - (v - lo) / (hi - lo) * (bottom - top), 1) end
    step = (right - left) / (length(series) - 1)

    points =
      series
      |> Enum.with_index()
      |> Enum.map(fn {row, i} ->
        v = Decimal.to_float(row.average)
        %{x: Float.round(left + i * step, 1), y: y.(v), value: row.average, week: row.week}
      end)

    line = points |> Enum.map_join(" L", &"#{&1.x} #{&1.y}") |> then(&("M" <> &1))
    first = hd(points)
    last = List.last(points)
    mid = (lo + hi) / 2

    grid =
      [hi, mid, lo]
      |> Enum.map(fn v -> %{y: y.(v), label: "Q" <> trim_float(v)} end)

    xlabels =
      points
      |> Enum.take_every(2)
      |> Enum.map(&%{x: &1.x, label: "S#{&1.week}"})

    %{
      line: line,
      area: "#{line} L#{last.x} #{bottom} L#{first.x} #{bottom} Z",
      grid: grid,
      xlabels: xlabels,
      first: first,
      last: last,
      label:
        "Gráfica: el precio promedio pasó de #{q(first.value)} en la semana #{first.week} " <>
          "a #{q(last.value)} en la semana #{last.week}"
    }
  end

  def chart_geometry(_series, _w, _h), do: nil

  defp trim_float(v) do
    if v == Float.round(v),
      do: Integer.to_string(trunc(v)),
      else: :erlang.float_to_binary(v, decimals: 1)
  end

  @doc """
  Titular de la gráfica semanal: "La súper subió Q1.40 el galón en 8 semanas".
  Devuelve `{texto_antes, monto, texto_despues}` o nil.
  """
  def weekly_headline(product, series) when length(series) >= 2 do
    first = hd(series).average
    last = List.last(series).average
    diff = Decimal.sub(last, first)
    name = product |> Products.label() |> headline_name()
    unit = Products.unit(product)
    weeks = length(series)

    case Decimal.compare(diff, 0) do
      :gt -> {"#{name} subió ", q(diff), " el #{unit} en #{weeks} semanas"}
      :lt -> {"#{name} bajó ", q(Decimal.abs(diff)), " el #{unit} en #{weeks} semanas"}
      :eq -> {"#{name} no cambió en #{weeks} semanas", nil, ""}
    end
  end

  def weekly_headline(_product, _series), do: nil

  defp headline_name("Súper"), do: "La súper"
  defp headline_name("Regular"), do: "La regular"
  defp headline_name("Diésel"), do: "El diésel"
  defp headline_name("Gas 25 lb"), do: "El gas de 25 lb"
  defp headline_name(other), do: other

  @doc """
  Tarjeta para redes (540×675, se descarga al doble) hecha toda en SVG para
  poder convertirla a PNG en el navegador.
  """
  attr :id, :string, required: true
  attr :product, :string, required: true
  attr :series, :list, required: true
  attr :municipios, :list, required: true

  def share_card(assigns) do
    series = assigns.series
    headline = weekly_headline(assigns.product, series)

    title =
      case headline do
        {a, b, c} -> a <> (b || "") <> c
        nil -> "Así se mueve el precio de la #{Products.label(assigns.product)}"
      end

    chart = chart_geometry(series, 476, 214)
    top = Enum.take(assigns.municipios, 3)
    max = top |> Enum.map(&Decimal.to_float(&1.average)) |> Enum.max(fn -> 1.0 end)
    week = series |> List.last() |> then(&(&1 && &1.week))

    assigns =
      assign(assigns,
        title_lines: wrap(title, 27),
        highlight: headline && elem(headline, 1),
        chart: chart,
        bars:
          Enum.with_index(top, fn m, i ->
            %{
              y: 0 + i * 24,
              name: m.municipio,
              value: q(m.average),
              width: Float.round(Decimal.to_float(m.average) / max * 250, 1),
              fill: if(i == 0, do: "#F4A261", else: "#6E8496")
            }
          end),
        reports: Enum.reduce(series, 0, &(&1.reports + &2)),
        week: week
      )

    ~H"""
    <svg
      id={@id}
      xmlns="http://www.w3.org/2000/svg"
      viewBox="0 0 540 675"
      width="540"
      height="675"
      role="img"
      aria-label={Enum.join(@title_lines, " ")}
      class="h-auto w-full max-w-[540px]"
    >
      <rect width="540" height="675" fill="#13212E" />
      <g font-family="Inter, Arial, sans-serif">
        <text x="32" y="50" fill="#F4A261" font-size="12" font-weight="600" letter-spacing="1.2">
          {if @week, do: "SEMANA #{@week} · ESCUINTLA", else: "ESCUINTLA"}
        </text>
        <text
          :for={{line, i} <- Enum.with_index(@title_lines)}
          x="32"
          y={88 + i * 36}
          fill="#FFFFFF"
          font-family="Space Grotesk, Arial, sans-serif"
          font-size="32"
          font-weight="700"
        >
          {title_line(line, @highlight)}
        </text>
        <text x="32" y={88 + length(@title_lines) * 36 - 6} fill="#B7C3CD" font-size="14">
          Precio promedio reportado por la gente, {String.downcase(Products.label(@product))}
        </text>
      </g>
      <g :if={@chart} transform={"translate(32 #{100 + length(@title_lines) * 36})"}>
        <g stroke="#2C3D4C" stroke-width="1">
          <line :for={g <- @chart.grid} x1="40" y1={g.y} x2="476" y2={g.y} />
        </g>
        <g fill="#8C9BA8" font-family="Inter, Arial, sans-serif" font-size="11">
          <text :for={g <- @chart.grid} x="0" y={g.y + 4}>{g.label}</text>
          <text :for={x <- @chart.xlabels} x={x.x} y="210" text-anchor="middle">{x.label}</text>
        </g>
        <path d={@chart.area} fill="#F4A261" fill-opacity="0.14" />
        <path
          d={@chart.line}
          fill="none"
          stroke="#F4A261"
          stroke-width="3.5"
          stroke-linejoin="round"
          stroke-linecap="round"
        />
        <circle
          cx={@chart.first.x}
          cy={@chart.first.y}
          r="5"
          fill="#13212E"
          stroke="#F4A261"
          stroke-width="3"
        />
        <circle cx={@chart.last.x} cy={@chart.last.y} r="6" fill="#F4A261" />
        <text
          x={@chart.last.x - 8}
          y={max(@chart.last.y - 11, 14)}
          fill="#FFFFFF"
          font-family="Space Grotesk, Arial, sans-serif"
          font-size="16"
          font-weight="700"
          text-anchor="end"
        >
          {q(@chart.last.value)}
        </text>
      </g>
      <g :if={@bars != []} transform="translate(32 424)" font-family="Inter, Arial, sans-serif">
        <text x="0" y="0" fill="#B7C3CD" font-size="13" font-weight="600">
          Esta semana, por municipio
        </text>
        <g :for={b <- @bars} transform={"translate(0 #{b.y + 14})"}>
          <text x="0" y="12" fill="#FFFFFF" font-size="13">{short_municipio(b.name)}</text>
          <rect x="130" y="1" width={b.width} height="14" rx="4" fill={b.fill} />
          <text
            x="476"
            y="13"
            fill="#FFFFFF"
            font-family="Space Grotesk, Arial, sans-serif"
            font-size="14"
            font-weight="700"
            text-anchor="end"
          >
            {b.value}
          </text>
        </g>
      </g>
      <line x1="32" y1="615" x2="508" y2="615" stroke="#2C3D4C" />
      <text x="32" y="640" fill="#8C9BA8" font-family="Inter, Arial, sans-serif" font-size="11">
        Fuente: {@reports} reportes ciudadanos en acomo.gt
      </text>
      <text
        x="508"
        y="648"
        fill="#FFFFFF"
        font-family="Space Grotesk, Arial, sans-serif"
        font-size="22"
        font-weight="700"
        text-anchor="end"
      >
        ¿A cómo<tspan fill="#F4A261">?</tspan>
      </text>
    </svg>
    """
  end

  defp title_line(line, nil), do: line

  defp title_line(line, highlight) do
    case String.split(line, highlight, parts: 2) do
      [before, rest] ->
        assigns = %{before: before, highlight: highlight, rest: rest}

        ~H"""
        {@before}<tspan fill="#F4A261">{@highlight}</tspan>{@rest}
        """

      _ ->
        line
    end
  end

  defp short_municipio("Santa Lucía Cotzumalguapa"), do: "Sta. Lucía Cotz."
  defp short_municipio("San Vicente Pacaya"), do: "S. Vicente Pacaya"
  defp short_municipio(name), do: name

  @doc false
  def wrap(text, width) do
    text
    |> String.split(" ")
    |> Enum.reduce([], fn
      word, [] ->
        [word]

      word, [line | rest] ->
        if String.length(line) + 1 + String.length(word) <= width,
          do: [line <> " " <> word | rest],
          else: [word, line | rest]
    end)
    |> Enum.reverse()
  end
end
