defmodule AcomoWeb.ReportFormComponent do
  @moduledoc """
  Formulario de reporte rápido: gasolinera, producto, precio y foto opcional.
  Se usa en /reportar (móvil) y en la columna derecha de la página principal
  en escritorio.
  """
  use AcomoWeb, :live_component

  alias Acomo.{Photos, Prices, Products}

  @impl true
  def mount(socket) do
    {:ok,
     socket
     |> assign(done: nil, error: nil, show_list: false, located: false, price: "")
     |> allow_upload(:foto,
       accept: ~w(.jpg .jpeg .png .webp),
       max_entries: 1,
       max_file_size: 8_000_000
     )}
  end

  @impl true
  def update(assigns, socket) do
    first? = !Map.has_key?(socket.assigns, :stations)
    socket = assign(socket, Map.take(assigns, [:id, :reporter_hash, :compact]))

    socket =
      if first? do
        stations = Prices.list_stations()

        product =
          if Products.valid?(assigns[:product]), do: assigns.product, else: Products.default_id()

        station_id =
          case Integer.parse(to_string(assigns[:station_id])) do
            {id, ""} -> if Enum.any?(stations, &(&1.id == id)), do: id
            _ -> nil
          end

        socket
        |> assign(stations: stations, product: product, station_id: station_id)
        |> assign(:show_list, is_nil(station_id))
        |> refresh_last()
        |> assign_form(%{})
      else
        socket
      end

    {:ok, assign_new(socket, :compact, fn -> false end)}
  end

  @impl true
  def handle_event("ubicacion", %{"lat" => lat, "lng" => lng}, socket)
      when is_number(lat) and is_number(lng) do
    stations = Prices.stations_near(lat, lng)

    socket =
      socket
      |> assign(stations: stations, located: true)
      |> then(fn s ->
        if is_nil(s.assigns.station_id) and stations != [] do
          s |> assign(station_id: hd(stations).id, show_list: false) |> refresh_last()
        else
          s
        end
      end)

    {:noreply, socket}
  end

  def handle_event("ubicacion", _params, socket), do: {:noreply, socket}

  def handle_event("toggle_list", _params, socket),
    do: {:noreply, update(socket, :show_list, &(!&1))}

  def handle_event("pick_station", %{"id" => id}, socket) do
    {:noreply,
     socket |> assign(station_id: String.to_integer(id), show_list: false) |> refresh_last()}
  end

  def handle_event("pick_product", %{"product" => product}, socket) do
    if Products.valid?(product) do
      {:noreply, socket |> assign(product: product) |> refresh_last()}
    else
      {:noreply, socket}
    end
  end

  def handle_event("validate", %{"report" => %{"price" => price}}, socket) do
    {:noreply, assign(socket, price: price, error: nil)}
  end

  def handle_event("validate", _params, socket), do: {:noreply, socket}

  def handle_event("cancel_foto", %{"ref" => ref}, socket),
    do: {:noreply, cancel_upload(socket, :foto, ref)}

  def handle_event("save", %{"report" => %{"price" => price}}, socket) do
    %{station_id: station_id, product: product, reporter_hash: hash} = socket.assigns

    attrs = %{station_id: station_id, product: product, price: normalize_price(price)}

    photo =
      socket
      |> consume_uploaded_entries(:foto, fn %{path: path}, entry ->
        {:ok, Photos.store!(path, entry.client_name)}
      end)
      |> List.first()

    case Prices.create_report(attrs, hash || "sin-conexion", photo) do
      {:ok, report} ->
        {:noreply, assign(socket, done: report, price: "", error: nil) |> assign_form(%{})}

      {:error, reason} ->
        if photo, do: Photos.delete(photo)
        {:noreply, handle_error(socket, reason, price)}
    end
  end

  def handle_event("otro", _params, socket) do
    {:noreply, socket |> assign(done: nil) |> refresh_last()}
  end

  defp handle_error(socket, :rate_limited, price),
    do:
      assign(socket,
        price: price,
        error: "Ya enviaste muchos reportes en la última hora. Probá más tarde."
      )

  defp handle_error(socket, :duplicate, price),
    do:
      assign(socket,
        price: price,
        error: "Ya reportaste este precio hace un rato. ¡Gracias!"
      )

  defp handle_error(socket, %Ecto.Changeset{} = changeset, price),
    do: socket |> assign(price: price, error: nil, form: to_form(changeset, as: :report))

  # Acepta "32,79", "Q32.79" y espacios.
  defp normalize_price(price) do
    price
    |> to_string()
    |> String.replace(~r/[Qq\s]/, "")
    |> String.replace(",", ".")
  end

  defp assign_form(socket, attrs),
    do:
      assign(
        socket,
        :form,
        to_form(Prices.change_report(%Acomo.Prices.Report{}, attrs), as: :report)
      )

  defp refresh_last(socket) do
    last =
      if socket.assigns.station_id,
        do: Prices.last_report(socket.assigns.station_id, socket.assigns.product)

    assign(socket, :last, last)
  end

  defp selected_station(assigns), do: Enum.find(assigns.stations, &(&1.id == assigns.station_id))

  defp price_errors(form) do
    Enum.map(form[:price].errors ++ form[:station_id].errors, fn {msg, opts} ->
      Enum.reduce(opts, msg, fn {k, v}, acc -> String.replace(acc, "%{#{k}}", to_string(v)) end)
    end)
  end

  defp hint(nil, _price), do: nil

  defp hint(last, price) do
    base = "El último reporte aquí fue #{q(last.price)}, #{ago(last.inserted_at)}."

    case Decimal.parse(normalize_price(price)) do
      {d, ""} ->
        case delta(Decimal.sub(d, last.price)) do
          "▲ " <> amount -> base <> " Subió #{amount}."
          "▼ " <> amount -> base <> " Bajó #{amount}."
          _ -> base
        end

      _ ->
        base
    end
  end

  @impl true
  def render(assigns) do
    assigns = assign(assigns, :station, selected_station(assigns))

    ~H"""
    <div id={@id} class="flex flex-1 flex-col">
      <div
        :if={@done}
        class="flex flex-1 flex-col items-center justify-center gap-3.5 px-6 py-12 text-center"
      >
        <div class="flex size-20 items-center justify-center rounded-full bg-cheap-soft">
          <.icon name="hero-check" class="size-10 text-cheap" />
        </div>
        <h2 class="font-display text-[26px] font-bold">¡Gracias! Ya quedó.</h2>
        <p class="text-[15px] leading-normal text-ink-2">
          {Products.label(@done.product)} a {q(@done.price)} en {@done.station.name}. Si te lo subieron, que se sepa.
        </p>
        <.link
          navigate={~p"/?producto=#{@done.product}"}
          class="mt-2.5 flex h-[52px] w-full items-center justify-center rounded-[14px] bg-ink text-base font-semibold text-white"
        >
          Ver el mapa
        </.link>
        <button
          type="button"
          phx-click="otro"
          phx-target={@myself}
          class="h-12 text-[15px] font-semibold text-link"
        >
          Reportar otro precio
        </button>
      </div>

      <.form
        :if={!@done}
        for={@form}
        id={"#{@id}-form"}
        phx-target={@myself}
        phx-change="validate"
        phx-submit="save"
        class={["flex flex-1 flex-col", if(@compact, do: "gap-4", else: "gap-[22px]")]}
      >
        <div class="flex flex-col gap-2">
          <div class="flex items-center justify-between">
            <span class="text-[13px] font-semibold text-muted">1. ¿Dónde estás?</span>
            <button
              :if={!@located}
              type="button"
              id={"#{@id}-geo"}
              phx-hook="Geo"
              phx-target={@myself}
              data-auto={!@compact && "true"}
              class="flex h-9 items-center gap-1 text-[13px] font-semibold text-link"
            >
              <.icon name="hero-map-pin" class="size-4" /> Usar mi ubicación
            </button>
          </div>

          <button
            :if={@station}
            type="button"
            phx-click="toggle_list"
            phx-target={@myself}
            aria-expanded={to_string(@show_list)}
            class="flex items-center gap-3 rounded-[14px] border-2 border-ink bg-white px-3.5 py-3 text-left"
          >
            <.icon name="hero-map-pin" class="size-[22px] shrink-0 text-cheap" />
            <span class="flex min-w-0 flex-1 flex-col gap-0.5">
              <span class="truncate text-[15px] font-semibold">{@station.name}</span>
              <span class="truncate text-xs text-muted">
                {[distance(@station.distance_m), @station.municipio, @station.address]
                |> Enum.reject(&is_nil/1)
                |> Enum.join(" · ")}
              </span>
            </span>
            <span class="text-[13px] font-semibold text-link">
              {if @show_list, do: "Cerrar", else: "Cambiar"}
            </span>
          </button>

          <p :if={!@station && @stations == []} class="text-sm text-muted">
            Todavía no hay gasolineras registradas.
          </p>

          <ul
            :if={@show_list && @stations != []}
            class="flex max-h-64 flex-col overflow-y-auto rounded-[14px] border border-line"
          >
            <li :for={s <- @stations} class="border-b border-line last:border-b-0">
              <button
                type="button"
                phx-click="pick_station"
                phx-value-id={s.id}
                phx-target={@myself}
                class={[
                  "flex w-full flex-col items-start gap-0.5 px-3.5 py-2.5 text-left hover:bg-soft",
                  s.id == @station_id && "bg-soft"
                ]}
              >
                <span class="text-[15px] font-medium">{s.name}</span>
                <span class="text-xs text-muted">
                  {[distance(s.distance_m), s.municipio] |> Enum.reject(&is_nil/1) |> Enum.join(" · ")}
                </span>
              </button>
            </li>
          </ul>
        </div>

        <div class="flex flex-col gap-2">
          <span class="text-[13px] font-semibold text-muted">2. ¿Qué producto?</span>
          <div class="grid grid-cols-2 gap-2" role="group" aria-label="Producto">
            <button
              :for={p <- Products.all()}
              type="button"
              phx-click="pick_product"
              phx-value-product={p.id}
              phx-target={@myself}
              aria-pressed={to_string(p.id == @product)}
              class={[
                "h-12 rounded-xl text-[15px]",
                if(p.id == @product,
                  do: "bg-ink font-semibold text-white",
                  else: "border border-line-2 bg-white font-medium text-ink"
                )
              ]}
            >
              {p.label}
            </button>
          </div>
        </div>

        <div class="flex flex-col gap-2">
          <label for={"#{@id}-price"} class="text-[13px] font-semibold text-muted">
            3. ¿A cómo está? (por {Products.unit(@product)})
          </label>
          <div class="flex items-center gap-2 rounded-2xl bg-soft px-4 py-1.5">
            <span class="font-display text-[34px] font-bold text-muted">Q</span>
            <input
              id={"#{@id}-price"}
              name="report[price]"
              value={@price}
              inputmode="decimal"
              autocomplete="off"
              placeholder="0.00"
              required
              class="w-full min-w-0 flex-1 border-0 bg-transparent py-1.5 font-display text-[44px] font-bold text-ink outline-none placeholder:text-faint"
            />
          </div>
          <span :if={hint(@last, @price)} class="text-xs text-muted">{hint(@last, @price)}</span>
          <p :for={msg <- price_errors(@form)} class="text-sm font-medium text-brand-dark">{msg}</p>
          <p :if={@error} class="text-sm font-medium text-brand-dark">{@error}</p>
        </div>

        <div class="flex flex-col gap-2">
          <label
            for={@uploads.foto.ref}
            class="flex h-14 cursor-pointer items-center gap-3 rounded-[14px] border-[1.5px] border-dashed border-faint bg-white px-4 text-[15px] font-medium"
          >
            <.icon name="hero-camera" class="size-[22px]" />
            <span>Agregar foto del rótulo <span class="text-muted">(opcional)</span></span>
          </label>
          <.live_file_input upload={@uploads.foto} class="sr-only" />
          <div :for={entry <- @uploads.foto.entries} class="flex items-center gap-3">
            <.live_img_preview entry={entry} class="size-14 rounded-lg object-cover" />
            <span class="flex-1 truncate text-sm">{entry.client_name}</span>
            <button
              type="button"
              phx-click="cancel_foto"
              phx-value-ref={entry.ref}
              phx-target={@myself}
              aria-label="Quitar foto"
              class="flex size-11 items-center justify-center"
            >
              <.icon name="hero-x-mark" class="size-5" />
            </button>
            <p :for={err <- upload_errors(@uploads.foto, entry)} class="text-sm text-brand-dark">
              {upload_error(err)}
            </p>
          </div>
          <p :for={err <- upload_errors(@uploads.foto)} class="text-sm text-brand-dark">
            {upload_error(err)}
          </p>
        </div>

        <div class={["flex flex-col items-center gap-2.5", !@compact && "mt-auto pb-2"]}>
          <button
            type="submit"
            disabled={is_nil(@station_id)}
            phx-disable-with="Enviando..."
            class="h-14 w-full rounded-2xl bg-brand text-[17px] font-bold text-white hover:bg-brand-dark disabled:opacity-50"
          >
            Enviar reporte
          </button>
          <span class="text-center text-xs text-muted">
            No pedimos tu nombre. Tu ubicación exacta no se publica.
          </span>
        </div>
      </.form>
    </div>
    """
  end

  defp upload_error(:too_large), do: "La foto pesa más de 8 MB."
  defp upload_error(:not_accepted), do: "Solo fotos JPG, PNG o WebP."
  defp upload_error(:too_many_files), do: "Solo una foto por reporte."
  defp upload_error(_), do: "No se pudo subir la foto."
end
