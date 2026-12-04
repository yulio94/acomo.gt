defmodule Acomo.Repo.Migrations.CreateStationsAndReports do
  use Ecto.Migration

  def up do
    execute "CREATE EXTENSION IF NOT EXISTS postgis"

    create table(:stations) do
      add :name, :string, null: false
      add :brand, :string
      add :municipio, :string, null: false
      add :address, :string
      add :lat, :float, null: false
      add :lng, :float, null: false
      add :active, :boolean, null: false, default: true

      timestamps(type: :utc_datetime)
    end

    # Índice espacial para ordenar gasolineras por distancia con PostGIS.
    execute """
    CREATE INDEX stations_geog_idx ON stations
      USING GIST ((ST_SetSRID(ST_MakePoint(lng, lat), 4326)::geography))
    """

    create index(:stations, [:municipio])

    create table(:reports) do
      add :station_id, references(:stations, on_delete: :delete_all), null: false
      add :product, :string, null: false
      add :price, :decimal, precision: 8, scale: 2, null: false
      add :photo_path, :string
      add :status, :string, null: false, default: "publicado"
      add :reporter_hash, :string, null: false

      timestamps(type: :utc_datetime, updated_at: false)
    end

    create index(:reports, [:product, :inserted_at])
    create index(:reports, [:station_id, :product, :inserted_at])
    create index(:reports, [:reporter_hash, :inserted_at])
  end

  def down do
    drop table(:reports)
    drop table(:stations)
  end
end
