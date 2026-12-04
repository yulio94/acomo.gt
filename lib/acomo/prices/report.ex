defmodule Acomo.Prices.Report do
  use Ecto.Schema
  import Ecto.Changeset

  alias Acomo.Products

  @statuses ~w(publicado oculto)

  schema "reports" do
    field :product, :string
    field :price, :decimal
    field :photo_path, :string
    field :status, :string, default: "publicado"
    field :reporter_hash, :string

    belongs_to :station, Acomo.Prices.Station

    timestamps(type: :utc_datetime, updated_at: false)
  end

  def statuses, do: @statuses

  @doc "Changeset para el formulario público."
  def changeset(report, attrs) do
    report
    |> cast(attrs, [:station_id, :product, :price])
    |> validate_required([:station_id, :product, :price],
      message: "falta este dato"
    )
    |> validate_inclusion(:product, Products.ids(), message: "elegí un producto")
    |> validate_price_range()
  end

  def status_changeset(report, status) do
    report
    |> change(status: status)
    |> validate_inclusion(:status, @statuses)
  end

  defp validate_price_range(changeset) do
    with product when is_binary(product) <- get_field(changeset, :product),
         %{min: min, max: max} <- Products.get(product),
         %Decimal{} = price <- get_field(changeset, :price) do
      if Decimal.lt?(price, min) or Decimal.gt?(price, max) do
        add_error(changeset, :price, "ese precio no parece correcto (entre Q%{min} y Q%{max})",
          min: min,
          max: max
        )
      else
        changeset
      end
    else
      _ -> changeset
    end
  end
end
