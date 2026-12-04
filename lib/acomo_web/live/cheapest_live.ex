defmodule AcomoWeb.CheapestLive do
  @moduledoc "¿Dónde está más barato? Ranking de gasolineras por producto."
  use AcomoWeb, :live_view

  alias Acomo.{Prices, Products}

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket), do: Prices.subscribe()
    {:ok, socket}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    product =
      if Products.valid?(params["producto"]), do: params["producto"], else: Products.default_id()

    {:noreply,
     socket
     |> assign(
       product: product,
       page_title: "¿Dónde está más barata la #{Products.label(product)}?"
     )
     |> load()}
  end

  @impl true
  def handle_info({event, _}, socket) when event in [:new_report, :report_status],
    do: {:noreply, load(socket)}

  defp load(socket) do
    rows = Prices.current_prices(socket.assigns.product)
    ranking = Prices.ranking(rows)

    assign(socket,
      ranking: ranking,
      summary: Prices.summary(rows),
      without: Enum.reject(rows, & &1.price)
    )
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} back={~p"/?producto=#{@product}"} title="¿Dónde está más barato?">
      <main class="mx-auto flex max-w-3xl flex-col pb-28 lg:pt-6">
        <h1 class="hidden px-5 pb-3 font-display text-3xl font-bold lg:block">
          ¿Dónde está más barato?
        </h1>
        <.product_tabs selected={@product} path={~p"/barato"} class="px-5 pt-2 pb-3" />

        <div class="mx-5 flex items-center justify-between rounded-2xl bg-soft px-4 py-3.5">
          <div class="flex flex-col gap-0.5">
            <span class="text-xs text-muted">Promedio en Escuintla</span>
            <span class="font-display text-[26px] font-bold">{q(@summary.average)}</span>
          </div>
          <div class="flex flex-col items-end gap-0.5">
            <span class="text-xs text-muted">vs. semana pasada</span>
            <span class={["font-display text-lg font-bold", delta_class(@summary.change)]}>
              {delta(@summary.change) || "—"}
            </span>
          </div>
        </div>

        <div class="flex items-center justify-between px-5 pt-4 pb-1.5">
          <span class="text-[13px] font-semibold text-muted">De más barato a más caro</span>
          <span class="text-xs text-muted">Últimos 7 días</span>
        </div>

        <ol :if={@ranking != []} class="flex flex-col gap-2 px-5">
          <.ranking_row :for={{row, i} <- Enum.with_index(@ranking, 1)} row={row} pos={i} />
        </ol>
        <p :if={@ranking == []} class="px-5 py-6 text-sm text-muted">
          Nadie ha reportado {Products.label(@product)} esta semana. ¿Sabés a cómo está? Reportalo.
        </p>

        <div :if={@without != []} class="flex flex-col gap-1 px-5 pt-5">
          <span class="text-[13px] font-semibold text-muted">Sin reportes esta semana</span>
          <p class="text-sm text-ink-2">
            {@without |> Enum.map(& &1.station.name) |> Enum.join(", ")}
          </p>
        </div>
      </main>

      <div class="fixed inset-x-5 bottom-[22px] z-10 mx-auto max-w-3xl">
        <.link
          navigate={~p"/reportar?producto=#{@product}"}
          class="flex h-14 items-center justify-center rounded-2xl bg-brand text-[17px] font-bold text-white shadow-lg hover:bg-brand-dark"
        >
          ¿Ves otro precio? Reportalo
        </.link>
      </div>
    </Layouts.app>
    """
  end
end
