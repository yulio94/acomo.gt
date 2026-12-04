defmodule AcomoWeb.Admin.StationsLive do
  @moduledoc "Registro de gasolineras: agregar, editar y desactivar."
  use AcomoWeb, :live_view

  import AcomoWeb.Admin.ReportsLive, only: [admin_nav: 1]

  alias Acomo.{Escuintla, Prices}
  alias Acomo.Prices.Station

  @impl true
  def mount(_params, _session, socket) do
    {:ok, socket |> assign(page_title: "Gasolineras") |> load() |> edit(%Station{})}
  end

  @impl true
  def handle_event("edit", %{"id" => id}, socket),
    do: {:noreply, edit(socket, Prices.get_station!(id))}

  def handle_event("new", _, socket), do: {:noreply, edit(socket, %Station{})}

  def handle_event("validate", %{"station" => params}, socket) do
    changeset = Prices.change_station(socket.assigns.station, params)
    {:noreply, assign(socket, form: to_form(changeset, action: :validate))}
  end

  def handle_event("save", %{"station" => params}, socket) do
    result =
      case socket.assigns.station do
        %Station{id: nil} -> Prices.create_station(params)
        station -> Prices.update_station(station, params)
      end

    case result do
      {:ok, station} ->
        {:noreply,
         socket
         |> put_flash(:info, "Gasolinera guardada: #{station.name}")
         |> load()
         |> edit(%Station{})}

      {:error, changeset} ->
        {:noreply, assign(socket, form: to_form(changeset))}
    end
  end

  defp load(socket), do: assign(socket, stations: Prices.list_stations(all: true))

  defp edit(socket, station) do
    assign(socket, station: station, form: to_form(Prices.change_station(station)))
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="mx-auto max-w-5xl px-5 py-6">
      <.admin_nav current={:stations} />
      <Layouts.flash_group flash={@flash} />

      <div class="mt-4 grid gap-8 lg:grid-cols-[1fr_340px]">
        <section>
          <h1 class="font-display text-2xl font-bold">Gasolineras</h1>
          <p class="mt-1 text-sm text-muted">
            Solo las gasolineras activas aparecen en el mapa y en el formulario de reporte.
          </p>
          <ul class="mt-4 divide-y divide-line rounded-xl border border-line">
            <li :for={s <- @stations} class="flex items-center gap-3 px-3 py-2.5">
              <span class="flex min-w-0 flex-1 flex-col">
                <span class={["font-semibold", !s.active && "text-muted line-through"]}>{s.name}</span>
                <span class="text-xs text-muted">
                  {[s.brand, s.municipio, s.address]
                  |> Enum.reject(&(&1 in [nil, ""]))
                  |> Enum.join(" · ")}
                </span>
              </span>
              <button
                type="button"
                phx-click="edit"
                phx-value-id={s.id}
                class="h-9 rounded-lg border border-line-2 px-3 text-sm font-semibold"
              >
                Editar
              </button>
            </li>
          </ul>
        </section>

        <section class="rounded-xl border border-line p-4">
          <h2 class="font-display text-lg font-bold">
            {if @station.id, do: "Editar gasolinera", else: "Nueva gasolinera"}
          </h2>
          <.form for={@form} id="station-form" phx-change="validate" phx-submit="save" class="mt-2">
            <.input field={@form[:name]} label="Nombre" />
            <.input field={@form[:brand]} label="Marca (opcional)" />
            <.input
              field={@form[:municipio]}
              type="select"
              label="Municipio"
              prompt="Elegí un municipio"
              options={Escuintla.municipios()}
            />
            <.input field={@form[:address]} label="Dirección o referencia (opcional)" />
            <div class="grid grid-cols-2 gap-2">
              <.input field={@form[:lat]} type="number" step="any" label="Latitud" />
              <.input field={@form[:lng]} type="number" step="any" label="Longitud" />
            </div>
            <p class="mb-2 text-xs text-muted">
              Tip: en Google Maps o OpenStreetMap, clic derecho sobre la gasolinera para copiar las coordenadas.
            </p>
            <.input field={@form[:active]} type="checkbox" label="Activa" />
            <div class="mt-3 flex gap-2">
              <button type="submit" class="h-11 rounded-xl bg-ink px-4 font-semibold text-white">Guardar</button>
              <button
                :if={@station.id}
                type="button"
                phx-click="new"
                class="h-11 rounded-xl border border-line-2 px-4 font-semibold"
              >
                Cancelar
              </button>
            </div>
          </.form>
        </section>
      </div>
    </div>
    """
  end
end
