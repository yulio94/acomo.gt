defmodule AcomoWeb.HomeLive do
  @moduledoc """
  Página principal: mapa de precios. En móvil muestra el mapa, la gasolinera
  más barata y el botón para reportar. En escritorio agrega el ranking, el
  formulario de reporte y el resumen semanal.
  """
  use AcomoWeb, :live_view

  alias Acomo.{Escuintla, Prices, Products}

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket), do: Prices.subscribe()

    {lat, lng} = Escuintla.center()

    {:ok,
     assign(socket,
       reporter_hash: AcomoWeb.Reporter.hash(socket),
       map_style: Application.fetch_env!(:acomo, :map_style),
       center: Jason.encode!([lng, lat])
     )}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    product =
      if Products.valid?(params["producto"]), do: params["producto"], else: Products.default_id()

    {:noreply,
     socket
     |> assign(product: product, page_title: "Precios de #{Products.label(product)} en Escuintla")
     |> load_prices()}
  end

  @impl true
  def handle_info({event, _report}, socket) when event in [:new_report, :report_status] do
    {:noreply, load_prices(socket)}
  end

  defp load_prices(socket) do
    product = socket.assigns.product
    rows = Prices.current_prices(product)
    ranking = Prices.ranking(rows)
    series = Prices.weekly_series(product)
    points = map_points(rows, ranking, product)

    socket
    |> assign(
      rows: rows,
      ranking: ranking,
      summary: Prices.summary(rows),
      series: series,
      headline: weekly_headline(product, series),
      points: points
    )
    |> push_event("map:points", %{points: points})
  end

  # Datos que el mapa (MapLibre) necesita para dibujar cada gasolinera.
  defp map_points(rows, ranking, product) do
    cheapest = List.first(ranking)

    Enum.map(rows, fn row ->
      kind =
        cond do
          is_nil(row.price) -> "none"
          cheapest && row.station.id == cheapest.station.id -> "cheap"
          delta_dir(row.delta) == :up -> "up"
          true -> "normal"
        end

      %{
        id: row.station.id,
        name: row.station.name,
        municipio: row.station.municipio,
        lat: row.station.lat,
        lng: row.station.lng,
        kind: kind,
        label:
          if(row.price,
            do: q(row.price) <> if(kind == "up", do: " ▲", else: ""),
            else: "Sin datos"
          ),
        detail:
          if(row.price,
            do: "#{Products.label(product)} · #{ago(row.reported_at)} · #{people(row.reports)}",
            else: "Nadie ha reportado #{Products.label(product)} esta semana"
          ),
        report_url: ~p"/reportar?estacion=#{row.station.id}&producto=#{product}"
      }
    end)
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} wide>
      <main class="mx-auto flex max-w-[1360px] flex-col pb-28 lg:gap-6 lg:px-8 lg:pt-7 lg:pb-12">
        <div class="hidden flex-wrap items-end justify-between gap-4 lg:flex">
          <div class="flex flex-col gap-1.5">
            <h1 class="font-display text-4xl font-bold tracking-tight">
              ¿A cómo está la gasolina en Escuintla?
            </h1>
            <p class="text-base text-muted">
              Precios reportados por la gente, actualizados en vivo. Si te lo subieron, que se sepa.
            </p>
          </div>
        </div>

        <.product_tabs selected={@product} path={~p"/"} class="px-5 pt-1.5 pb-3 lg:p-0" />

        <div class="flex flex-wrap items-stretch gap-5">
          <%!-- Ranking (solo escritorio) --%>
          <section
            id="barato"
            class="hidden min-w-0 flex-[1_1_300px] flex-col gap-3.5 rounded-[20px] border border-line bg-white p-5 lg:flex"
          >
            <div class="flex items-start justify-between">
              <div class="flex flex-col gap-0.5">
                <span class="text-xs text-muted">Promedio {String.downcase(
                  Acomo.Products.label(@product)
                )}</span>
                <span class="font-display text-[28px] font-bold">{q(@summary.average)}</span>
              </div>
              <span :if={@summary.change} class={["text-sm font-bold", delta_class(@summary.change)]}>
                {delta(@summary.change)} esta semana
              </span>
            </div>
            <h2 class="font-display text-lg font-bold">Más barato hoy</h2>
            <ol :if={@ranking != []} class="flex flex-col gap-2.5">
              <.ranking_row
                :for={{row, i} <- Enum.with_index(Enum.take(@ranking, 5), 1)}
                row={row}
                pos={i}
                compact
              />
            </ol>
            <p :if={@ranking == []} class="text-sm text-muted">
              Todavía no hay reportes esta semana. ¡Sé la primera persona en reportar!
            </p>
            <.link
              navigate={~p"/barato?producto=#{@product}"}
              class="mt-auto text-sm font-semibold text-link"
            >
              Ver las {@summary.stations} gasolineras
            </.link>
          </section>

          <%!-- Mapa --%>
          <section
            aria-label="Mapa de precios"
            class="relative mx-3 h-[400px] min-w-0 flex-[999_1_520px] overflow-hidden rounded-[20px] bg-[#EAF0EC] lg:mx-0 lg:h-[600px] lg:border lg:border-line"
          >
            <div
              id="mapa"
              phx-hook="PriceMap"
              phx-update="ignore"
              data-style={@map_style}
              data-center={@center}
              data-points={Jason.encode!(@points)}
              class="h-full w-full"
            >
            </div>
            <div class="pointer-events-none absolute bottom-3 left-3 flex flex-wrap gap-2.5 rounded-xl bg-white/95 px-3 py-2 text-[11px] text-ink-2 lg:bottom-4 lg:left-4 lg:gap-3.5 lg:text-xs">
              <span class="flex items-center gap-1.5"><span class="size-2.5 rounded-[3px] bg-cheap"></span>Más barato</span>
              <span class="flex items-center gap-1.5"><span class="size-2.5 rounded-[3px] bg-brand"></span>Subió esta semana</span>
              <span class="hidden items-center gap-1.5 lg:flex"><span class="size-2.5 rounded-[3px] border border-dashed border-faint"></span>Sin reportes</span>
            </div>
          </section>

          <%!-- Más barato (solo móvil) --%>
          <section class="flex w-full flex-col gap-2.5 px-5 pt-4 lg:hidden">
            <div class="flex items-baseline justify-between">
              <h2 class="font-display text-[17px] font-bold">
                Más barato hoy · {Acomo.Products.label(@product)}
              </h2>
              <.link
                navigate={~p"/barato?producto=#{@product}"}
                class="text-sm font-semibold text-link"
              >
                Ver todas
              </.link>
            </div>
            <div
              :if={top = List.first(@ranking)}
              class="flex items-center gap-3 rounded-[14px] border border-line p-3"
            >
              <div class="flex min-w-0 flex-1 flex-col gap-0.5">
                <span class="truncate text-[15px] font-semibold">{top.station.name}</span>
                <span class="truncate text-xs text-muted">
                  {top.station.municipio} · reportado {ago(top.reported_at)} · {people(top.reports)}
                </span>
              </div>
              <span class="font-display text-[22px] font-bold text-cheap">{q(top.price)}</span>
            </div>
            <p :if={@ranking == []} class="text-sm text-muted">
              Todavía no hay reportes esta semana.
            </p>
          </section>

          <%!-- Reportar (solo escritorio) --%>
          <section
            id="reportar"
            class="hidden min-w-0 flex-[1_1_300px] flex-col gap-4 rounded-[20px] border border-line bg-white p-5 lg:flex"
          >
            <h2 class="font-display text-lg font-bold">¿A cómo está? Reportalo.</h2>
            <.live_component
              module={AcomoWeb.ReportFormComponent}
              id="reporte-escritorio"
              product={@product}
              reporter_hash={@reporter_hash}
              compact
            />
          </section>
        </div>

        <%!-- Resumen semanal --%>
        <section
          id="semanal"
          class="mx-3 mt-6 flex flex-wrap items-center gap-8 rounded-3xl bg-night p-6 text-white lg:mx-0 lg:mt-0 lg:p-8"
        >
          <div class="flex min-w-0 flex-[1_1_320px] flex-col gap-3">
            <span class="text-xs font-semibold tracking-[1.2px] text-sun uppercase">
              Resumen semanal · Escuintla
            </span>
            <h2 :if={@headline} class="font-display text-[28px] leading-tight font-bold">
              {elem(@headline, 0)}<span class="text-sun">{elem(@headline, 1)}</span>{elem(
                @headline,
                2
              )}
            </h2>
            <h2 :if={!@headline} class="font-display text-[28px] leading-tight font-bold">
              Así se mueve el precio, semana a semana
            </h2>
            <p class="text-sm text-night-muted">
              Promedio de lo que reportó la gente. Descargá la gráfica y compartila.
            </p>
            <div class="mt-1.5 flex flex-wrap gap-2.5">
              <.link
                navigate={~p"/semanal?producto=#{@product}"}
                class="flex h-11 items-center rounded-xl bg-sun px-4 text-sm font-bold text-night"
              >
                Ver y descargar imagen
              </.link>
            </div>
          </div>
          <div class="min-w-0 flex-[2_1_480px]">
            <.weekly_chart series={@series} />
          </div>
        </section>

        <footer
          id="como"
          class="flex flex-wrap justify-between gap-3 px-5 pt-6 text-[13px] text-muted lg:px-0 lg:pt-2"
        >
          <span>
            ¿A cómo? es una plataforma ciudadana. Los precios los reporta la gente; un reporte vale por 7 días.
          </span>
          <span>acomo.gt</span>
        </footer>
      </main>

      <div class="fixed inset-x-5 bottom-[22px] z-10 lg:hidden">
        <.link
          navigate={~p"/reportar?producto=#{@product}"}
          class="flex h-14 items-center justify-center gap-2.5 rounded-2xl bg-brand text-[17px] font-bold text-white shadow-lg"
        >
          <.icon name="hero-plus" class="size-5" /> ¿A cómo está? Reportalo
        </.link>
      </div>
    </Layouts.app>
    """
  end
end
