defmodule AcomoWeb.ReportLive do
  @moduledoc "Pantalla de reporte rápido (móvil primero)."
  use AcomoWeb, :live_view

  @impl true
  def mount(params, _session, socket) do
    {:ok,
     assign(socket,
       page_title: "Reportar precio",
       reporter_hash: AcomoWeb.Reporter.hash(socket),
       product: params["producto"],
       station_id: params["estacion"]
     )}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} back={~p"/"} title="Reportar precio">
      <main class="mx-auto flex min-h-[calc(100dvh-72px)] max-w-md flex-col px-5 pt-2 pb-4 lg:pt-8">
        <h1 class="mb-5 hidden font-display text-2xl font-bold lg:block">¿A cómo está? Reportalo.</h1>
        <.live_component
          module={AcomoWeb.ReportFormComponent}
          id="reporte"
          product={@product}
          station_id={@station_id}
          reporter_hash={@reporter_hash}
        />
      </main>
    </Layouts.app>
    """
  end
end
