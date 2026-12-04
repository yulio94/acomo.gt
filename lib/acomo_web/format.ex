defmodule AcomoWeb.Format do
  @moduledoc "Formatos de precios y tiempos para mostrar en la página."

  @doc ~S|q(Decimal.new("31.9")) => "Q31.90"|
  def q(nil), do: "—"
  def q(%Decimal{} = d), do: "Q" <> (d |> Decimal.round(2) |> Decimal.to_string(:normal))
  def q(n) when is_number(n), do: q(Decimal.from_float(n * 1.0))

  @doc "Cambio con flecha: ▲ Q0.42, ▼ Q0.10 o = igual."
  def delta(nil), do: nil

  def delta(%Decimal{} = d) do
    case Decimal.compare(d, 0) do
      :gt -> "▲ " <> q(d)
      :lt -> "▼ " <> q(Decimal.abs(d))
      :eq -> "= igual"
    end
  end

  def delta_dir(nil), do: :none

  def delta_dir(%Decimal{} = d) do
    case Decimal.compare(d, 0) do
      :gt -> :up
      :lt -> :down
      :eq -> :same
    end
  end

  def ago(nil), do: nil

  def ago(%DateTime{} = dt) do
    seconds = DateTime.diff(DateTime.utc_now(), dt)

    cond do
      seconds < 60 -> "hace un momento"
      seconds < 3600 -> "hace #{div(seconds, 60)} min"
      seconds < 86_400 -> "hace #{div(seconds, 3600)} h"
      seconds < 2 * 86_400 -> "ayer"
      true -> "hace #{div(seconds, 86_400)} días"
    end
  end

  def people(1), do: "1 reporte"
  def people(n), do: "#{n} reportes"

  @doc "Distancia legible: 120 m, 3.4 km."
  def distance(nil), do: nil
  def distance(m) when m < 1000, do: "a #{round(m / 10) * 10} m"
  def distance(m), do: "a #{:erlang.float_to_binary(m / 1000, decimals: 1)} km"
end
