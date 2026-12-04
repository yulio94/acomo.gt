defmodule Acomo.Prices.Station do
  use Ecto.Schema
  import Ecto.Changeset

  schema "stations" do
    field :name, :string
    field :brand, :string
    field :municipio, :string
    field :address, :string
    field :lat, :float
    field :lng, :float
    field :active, :boolean, default: true
    # Solo se llena en consultas que ordenan por distancia.
    field :distance_m, :float, virtual: true

    has_many :reports, Acomo.Prices.Report

    timestamps(type: :utc_datetime)
  end

  def changeset(station, attrs) do
    station
    |> cast(attrs, [:name, :brand, :municipio, :address, :lat, :lng, :active])
    |> validate_required([:name, :municipio, :lat, :lng])
    |> validate_inclusion(:municipio, Acomo.Escuintla.municipios(),
      message: "no es un municipio de Escuintla"
    )
    |> validate_number(:lat,
      greater_than: 13.5,
      less_than: 14.7,
      message: "está fuera de Escuintla"
    )
    |> validate_number(:lng,
      greater_than: -91.7,
      less_than: -90.4,
      message: "está fuera de Escuintla"
    )
    |> validate_length(:name, max: 120)
  end
end
