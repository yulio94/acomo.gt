# Datos de ejemplo para desarrollo:
#
#     mix run priv/repo/seeds.exs
#
# Las gasolineras son FICTICIAS (marca "Ejemplo") y sirven para ver el mapa con
# datos. Las reales se registran desde /admin/gasolineras. En :dev también se
# crean reportes de ejemplo de las últimas 8 semanas.

alias Acomo.Repo
alias Acomo.Prices.{Report, Station}

if Repo.aggregate(Station, :count) == 0 do
  stations = [
    {"Gasolinera El Cruce", "Escuintla", "Km 58, CA-9", 14.2985, -90.7893},
    {"Estación Km 62", "Escuintla", "Km 62, CA-9", 14.2700, -90.7990},
    {"Servicentro La Ceiba", "Masagua", "Entrada a Masagua", 14.2045, -90.8540},
    {"Gasolinera Las Palmas", "Palín", "Km 37, CA-9", 14.4020, -90.6950},
    {"Servicio El Puerto", "Iztapa", "Calle principal", 13.9350, -90.7110},
    {"Gasolinera San Juan", "Santa Lucía Cotzumalguapa", "Km 90, CA-2", 14.3330, -91.0230},
    {"Estación El Pacífico", "San José", "Entrada al puerto", 13.9390, -90.8190},
    {"Servicentro La Democracia", "La Democracia", "Km 92, carretera a Sipacate", 14.2290,
     -90.9460},
    {"Gasolinera Siquinalá", "Siquinalá", "Km 80, CA-2", 14.3080, -90.9650},
    {"Estación Tiquisate", "Tiquisate", "Entrada a Tiquisate", 14.2840, -91.3640}
  ]

  for {name, municipio, address, lat, lng} <- stations do
    Repo.insert!(%Station{
      name: name,
      brand: "Ejemplo",
      municipio: municipio,
      address: address,
      lat: lat,
      lng: lng
    })
  end
end

if Mix.env() == :dev and Repo.aggregate(Report, :count) == 0 do
  base = %{
    "super" => 32.40,
    "regular" => 31.00,
    "diesel" => 29.70,
    "gas25" => 148.0
  }

  now = DateTime.utc_now() |> DateTime.truncate(:second)
  :rand.seed(:exsss, {1, 2, 3})

  for station <- Repo.all(Station),
      {product, price} <- base,
      days_ago <- [52, 45, 38, 31, 24, 17, 10, 6, 3, 1],
      # No todas las gasolineras tienen todos los datos.
      :rand.uniform() > 0.2 do
    # Los precios suben un poco cada semana, con ruido por gasolinera.
    trend = (60 - days_ago) * if product == "gas25", do: 0.05, else: 0.025
    noise = (:rand.uniform() - 0.5) * if product == "gas25", do: 6, else: 1.2
    value = price + trend + noise

    Repo.insert!(%Report{
      station_id: station.id,
      product: product,
      price: value |> Decimal.from_float() |> Decimal.round(2),
      reporter_hash: "seed",
      inserted_at: DateTime.add(now, -days_ago * 86_400 - :rand.uniform(36_000))
    })
  end
end
