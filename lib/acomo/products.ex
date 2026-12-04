defmodule Acomo.Products do
  @moduledoc """
  Catálogo fijo del MVP. Los rangos son límites de cordura: un precio fuera
  del rango se rechaza al reportar (casi siempre es un error de dedo).
  """

  @products [
    %{id: "super", label: "Súper", unit: "galón", min: 15, max: 60},
    %{id: "regular", label: "Regular", unit: "galón", min: 15, max: 60},
    %{id: "diesel", label: "Diésel", unit: "galón", min: 15, max: 60},
    %{id: "gas25", label: "Gas 25 lb", unit: "cilindro", min: 80, max: 350}
  ]

  def all, do: @products
  def ids, do: Enum.map(@products, & &1.id)
  def default_id, do: "super"
  def get(id), do: Enum.find(@products, &(&1.id == id))
  def valid?(id), do: id in ids()

  def label(id), do: (get(id) || %{label: id}).label
  def unit(id), do: (get(id) || %{unit: "unidad"}).unit
end
