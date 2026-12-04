defmodule AcomoWeb.Layouts do
  @moduledoc """
  This module holds layouts and related functionality
  used by your application.
  """
  use AcomoWeb, :html

  # Embed all files in layouts/* within this module.
  # The default root.html.heex file contains the HTML
  # skeleton of your application, namely HTML headers
  # and other static content.
  embed_templates "layouts/*"

  @doc """
  Layout público de ¿A cómo?. En móvil solo muestra el logo y la zona; en
  escritorio agrega la navegación y el botón para reportar.

  `wide` usa el ancho completo de escritorio (página principal); si no, el
  contenido queda en una columna angosta como en el diseño móvil.
  """
  attr :flash, :map, required: true
  attr :wide, :boolean, default: false
  attr :back, :string, default: nil, doc: "si se da, muestra un botón para volver en móvil"
  attr :title, :string, default: nil, doc: "título de la pantalla en móvil junto al botón volver"
  slot :inner_block, required: true

  def app(assigns) do
    ~H"""
    <div class={["min-h-screen", @wide && "lg:bg-page"]}>
      <header class={["bg-white", @wide && "lg:border-b lg:border-line"]}>
        <div class={[
          "mx-auto flex items-center gap-4 px-5 pt-4 pb-2 lg:px-8 lg:py-3.5",
          if(@wide, do: "max-w-[1360px]", else: "max-w-3xl")
        ]}>
          <.link
            :if={@back}
            navigate={@back}
            aria-label="Volver"
            class="-ml-3 flex size-11 items-center justify-center rounded-xl text-ink lg:hidden"
          >
            <.icon name="hero-chevron-left" class="size-6" />
          </.link>
          <h1 :if={@back && @title} class="font-display text-xl font-bold lg:hidden">{@title}</h1>

          <.link navigate={~p"/"} class={["flex flex-col gap-0.5", @back && "hidden lg:flex"]}>
            <.logo class="text-[26px]" />
            <span class="text-xs text-muted lg:hidden">Precios reportados por la gente</span>
          </.link>

          <nav aria-label="Principal" class="hidden flex-1 items-center gap-6 lg:flex">
            <.link navigate={~p"/"} class="text-[15px] font-medium text-ink-2 hover:text-ink">
              Mapa
            </.link>
            <.link navigate={~p"/barato"} class="text-[15px] font-medium text-ink-2 hover:text-ink">
              Más barato
            </.link>
            <.link navigate={~p"/semanal"} class="text-[15px] font-medium text-ink-2 hover:text-ink">
              Resumen semanal
            </.link>
            <a href={~p"/#como"} class="text-[15px] font-medium text-ink-2 hover:text-ink">
              Cómo funciona
            </a>
          </nav>

          <span class={[
            "ml-auto flex h-10 items-center gap-1.5 rounded-full border border-line-2 px-3.5 text-sm font-semibold lg:ml-0",
            @back && "hidden lg:flex"
          ]}>
            <.icon name="hero-map-pin" class="size-4" /> Escuintla
          </span>
          <.link
            navigate={~p"/reportar"}
            class="hidden h-11 items-center rounded-xl bg-brand px-5 text-[15px] font-bold text-white hover:bg-brand-dark lg:flex"
          >
            Reportar precio
          </.link>
        </div>
      </header>

      {render_slot(@inner_block)}

      <.flash_group flash={@flash} />
    </div>
    """
  end

  attr :class, :string, default: nil

  def logo(assigns) do
    ~H"""
    <span class={["font-display font-bold tracking-tight text-ink", @class]}>
      ¿A cómo<span class="text-brand">?</span>
    </span>
    """
  end

  @doc """
  Shows the flash group with standard titles and content.

  ## Examples

      <.flash_group flash={@flash} />
  """
  attr :flash, :map, required: true, doc: "the map of flash messages"
  attr :id, :string, default: "flash-group", doc: "the optional id of flash container"

  def flash_group(assigns) do
    ~H"""
    <div id={@id} aria-live="polite">
      <.flash kind={:info} flash={@flash} />
      <.flash kind={:error} flash={@flash} />

      <.flash
        id="client-error"
        kind={:error}
        title="Sin conexión"
        phx-disconnected={
          show(".phx-client-error #client-error")
          |> JS.remove_attribute("hidden", to: ".phx-client-error #client-error")
        }
        phx-connected={hide("#client-error") |> JS.set_attribute({"hidden", ""})}
        hidden
      >
        Reconectando <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
      </.flash>

      <.flash
        id="server-error"
        kind={:error}
        title="Algo salió mal"
        phx-disconnected={
          show(".phx-server-error #server-error")
          |> JS.remove_attribute("hidden", to: ".phx-server-error #server-error")
        }
        phx-connected={hide("#server-error") |> JS.set_attribute({"hidden", ""})}
        hidden
      >
        Reconectando <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
      </.flash>
    </div>
    """
  end
end
