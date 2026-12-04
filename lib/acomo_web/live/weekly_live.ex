defmodule AcomoWeb.WeeklyLive do
  @moduledoc "Resumen semanal: la gráfica para compartir en redes."
  use AcomoWeb, :live_view

  alias Acomo.{Prices, Products}

  @impl true
  def handle_params(params, _uri, socket) do
    product =
      if Products.valid?(params["producto"]), do: params["producto"], else: Products.default_id()

    series = Prices.weekly_series(product)
    rows = Prices.current_prices(product)

    share_text =
      case weekly_headline(product, series) do
        {a, b, c} ->
          "#{a}#{b}#{c} en Escuintla, según lo que reporta la gente. ¿A cómo está donde vos? "

        nil ->
          "¿A cómo está la #{Products.label(product)} en Escuintla? "
      end

    {:noreply,
     assign(socket,
       page_title: "Resumen semanal",
       product: product,
       series: series,
       municipios: Prices.by_municipio(rows),
       share_url: "https://wa.me/?text=" <> URI.encode_www_form(share_text <> url(~p"/"))
     )}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} back={~p"/?producto=#{@product}"} title="Resumen semanal">
      <main class="mx-auto flex max-w-3xl flex-col gap-4 px-5 pt-2 pb-10 lg:pt-8">
        <h1 class="hidden font-display text-3xl font-bold lg:block">Resumen semanal</h1>
        <.product_tabs selected={@product} path={~p"/semanal"} />
        <p class="text-sm text-muted">
          Promedio de los reportes de las últimas 8 semanas. Descargá la imagen y compartila en redes.
        </p>

        <div class="overflow-hidden rounded-2xl">
          <.share_card
            id="tarjeta-semanal"
            product={@product}
            series={@series}
            municipios={@municipios}
          />
        </div>

        <div class="flex flex-wrap gap-2.5">
          <button
            id="descargar-png"
            type="button"
            phx-hook="DownloadPng"
            data-target="tarjeta-semanal"
            data-filename={"acomo-semanal-#{@product}.png"}
            class="flex h-12 items-center gap-2 rounded-xl bg-ink px-5 text-[15px] font-semibold text-white"
          >
            <.icon name="hero-arrow-down-tray" class="size-5" /> Descargar imagen
          </button>
          <a
            href={@share_url}
            target="_blank"
            rel="noopener"
            class="flex h-12 items-center rounded-xl border border-line-2 px-5 text-[15px] font-semibold"
          >
            Compartir por WhatsApp
          </a>
        </div>
      </main>
    </Layouts.app>
    """
  end
end
