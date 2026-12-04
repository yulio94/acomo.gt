defmodule AcomoWeb.Admin.ReportsLive do
  @moduledoc """
  Moderación básica: lista de reportes recientes, con los atípicos marcados
  (más de 15 % lejos de la mediana actual). Un reporte oculto deja de contar
  en el mapa y en los promedios.
  """
  use AcomoWeb, :live_view

  alias Acomo.{Prices, Products}

  @filters [{"todos", "Todos"}, {"con_foto", "Con foto"}, {"ocultos", "Ocultos"}]

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket), do: Prices.subscribe()
    {:ok, assign(socket, page_title: "Moderación", filters: @filters, photo: nil)}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    filter =
      if params["filtro"] in Enum.map(@filters, &elem(&1, 0)), do: params["filtro"], else: "todos"

    {:noreply, socket |> assign(filter: filter) |> load()}
  end

  @impl true
  def handle_event("set_status", %{"id" => id, "status" => status}, socket) do
    report = Prices.get_report!(id)
    {:ok, _} = Prices.set_report_status(report, status)
    {:noreply, load(socket)}
  end

  def handle_event("photo", %{"name" => name}, socket),
    do: {:noreply, assign(socket, photo: name)}

  def handle_event("close_photo", _, socket), do: {:noreply, assign(socket, photo: nil)}

  @impl true
  def handle_info({event, _}, socket) when event in [:new_report, :report_status],
    do: {:noreply, load(socket)}

  defp load(socket) do
    assign(socket, reports: Prices.list_reports(socket.assigns.filter), medians: Prices.medians())
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="mx-auto max-w-5xl px-5 py-6">
      <.admin_nav current={:reports} />
      <h1 class="mt-4 font-display text-2xl font-bold">Reportes</h1>
      <p class="mt-1 text-sm text-muted">
        Los reportes se publican al instante. Ocultá los que estén mal; dejan de contar en el mapa y en los promedios.
        Los marcados como <span class="font-semibold text-brand-dark">atípico</span>
        están a más de 15 % de la mediana actual.
      </p>

      <nav class="mt-4 flex gap-2">
        <.link
          :for={{key, label} <- @filters}
          patch={~p"/admin?filtro=#{key}"}
          class={[
            "flex h-9 items-center rounded-full px-3.5 text-sm",
            if(key == @filter, do: "bg-ink font-semibold text-white", else: "border border-line-2")
          ]}
        >
          {label}
        </.link>
      </nav>

      <div class="mt-4 overflow-x-auto rounded-xl border border-line">
        <table class="w-full text-left text-sm">
          <thead class="bg-soft text-xs text-muted">
            <tr>
              <th class="px-3 py-2">Cuándo</th>
              <th class="px-3 py-2">Gasolinera</th>
              <th class="px-3 py-2">Producto</th>
              <th class="px-3 py-2 text-right">Precio</th>
              <th class="px-3 py-2">Foto</th>
              <th class="px-3 py-2">Estado</th>
              <th class="px-3 py-2"></th>
            </tr>
          </thead>
          <tbody>
            <tr
              :for={r <- @reports}
              class={["border-t border-line", r.status == "oculto" && "bg-soft text-muted"]}
            >
              <td class="px-3 py-2 whitespace-nowrap">{ago(r.inserted_at)}</td>
              <td class="px-3 py-2">
                {r.station.name}<br /><span class="text-xs text-muted">{r.station.municipio}</span>
              </td>
              <td class="px-3 py-2">{Products.label(r.product)}</td>
              <td class="px-3 py-2 text-right font-display font-bold whitespace-nowrap">
                {q(r.price)}
                <span
                  :if={Prices.outlier?(r, @medians)}
                  class="ml-1 rounded bg-[#FDE8DF] px-1.5 py-0.5 font-sans text-[11px] font-semibold text-brand-dark"
                >
                  atípico
                </span>
              </td>
              <td class="px-3 py-2">
                <button
                  :if={r.photo_path}
                  type="button"
                  phx-click="photo"
                  phx-value-name={r.photo_path}
                  class="font-semibold text-link"
                >
                  Ver
                </button>
              </td>
              <td class="px-3 py-2">{r.status}</td>
              <td class="px-3 py-2 text-right">
                <button
                  :if={r.status == "publicado"}
                  type="button"
                  phx-click="set_status"
                  phx-value-id={r.id}
                  phx-value-status="oculto"
                  class="h-9 rounded-lg border border-line-2 px-3 font-semibold"
                >
                  Ocultar
                </button>
                <button
                  :if={r.status == "oculto"}
                  type="button"
                  phx-click="set_status"
                  phx-value-id={r.id}
                  phx-value-status="publicado"
                  class="h-9 rounded-lg border border-line-2 px-3 font-semibold"
                >
                  Publicar
                </button>
              </td>
            </tr>
          </tbody>
        </table>
        <p :if={@reports == []} class="p-4 text-sm text-muted">No hay reportes.</p>
      </div>

      <div
        :if={@photo}
        class="fixed inset-0 z-50 flex items-center justify-center bg-black/70 p-4"
        phx-click="close_photo"
        phx-window-keydown="close_photo"
        phx-key="Escape"
      >
        <img
          src={~p"/admin/fotos/#{@photo}"}
          alt="Foto de evidencia del reporte"
          class="max-h-full max-w-full rounded-lg"
        />
      </div>
    </div>
    """
  end

  attr :current, :atom, required: true

  def admin_nav(assigns) do
    ~H"""
    <nav class="flex items-center gap-5 border-b border-line pb-3 text-sm">
      <.link navigate={~p"/"} class="font-display text-lg font-bold">¿A cómo<span class="text-brand">?</span></.link>
      <span class="text-muted">Moderación</span>
      <.link navigate={~p"/admin"} class={["font-semibold", @current == :reports && "text-link"]}>Reportes</.link>
      <.link
        navigate={~p"/admin/gasolineras"}
        class={["font-semibold", @current == :stations && "text-link"]}
      >
        Gasolineras
      </.link>
    </nav>
    """
  end
end
