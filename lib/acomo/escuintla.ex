defmodule Acomo.Escuintla do
  @moduledoc """
  Municipios del departamento de Escuintla con un punto aproximado de su
  cabecera. Solo se usan para centrar el mapa y validar el municipio de cada
  gasolinera.
  """

  @center {14.12, -90.92}

  @municipios [
    {"Escuintla", 14.3050, -90.7850},
    {"Santa Lucía Cotzumalguapa", 14.3333, -91.0167},
    {"La Democracia", 14.2311, -90.9470},
    {"Siquinalá", 14.3070, -90.9660},
    {"Masagua", 14.2020, -90.8570},
    {"Tiquisate", 14.2830, -91.3670},
    {"La Gomera", 14.0830, -91.0500},
    {"Guanagazapa", 14.2260, -90.6450},
    {"San José", 13.9270, -90.8220},
    {"Iztapa", 13.9330, -90.7080},
    {"Palín", 14.4050, -90.6980},
    {"San Vicente Pacaya", 14.4160, -90.6390},
    {"Nueva Concepción", 14.2000, -91.3000},
    {"Sipacate", 13.9340, -91.1480}
  ]

  def center, do: @center
  def municipios, do: Enum.map(@municipios, &elem(&1, 0))
  def valid?(name), do: name in municipios()
end
