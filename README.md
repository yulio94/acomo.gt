# ¿A cómo?

Plataforma ciudadana para reportar y seguir precios en Guatemala (acomo.gt).
Este es el MVP: **solo web, solo Escuintla**, con súper, regular, diésel y gas
propano de 25 lb.

## Qué hace

- **Mapa de precios** (`/`): cada gasolinera registrada con su precio actual.
  Verde = la más barata, naranja = subió esta semana, punteado = sin datos.
  Se actualiza en vivo cuando alguien reporta.
- **Reportar** (`/reportar`): gasolinera (con "usar mi ubicación" para ordenar
  por cercanía), producto, precio y foto opcional del rótulo. Sin nombre ni
  cuenta.
- **¿Dónde está más barato?** (`/barato`): ranking, promedio de Escuintla y
  cambio contra la semana pasada.
- **Resumen semanal** (`/semanal`): gráfica para redes (se descarga en PNG de
  1080×1350) y enlace para compartir por WhatsApp.
- **Moderación** (`/admin`, usuario y contraseña): ocultar o volver a publicar
  reportes, ver fotos, reportes atípicos marcados, y registrar gasolineras
  (`/admin/gasolineras`).

### Reglas de los datos

- El precio actual de una gasolinera es su **último reporte publicado de los
  últimos 7 días**.
- "Subió esta semana" compara ese precio contra el último reporte de 7 a 14
  días atrás.
- Los reportes se publican al instante; la moderación los puede ocultar.
- Un reporte es **atípico** si está a más de 15 % de la mediana actual.
- Contra spam: máximo 12 reportes por hora por persona, y no se repite el mismo
  producto en la misma gasolinera durante 30 minutos. "Persona" es un HMAC de
  la IP con la fecha: no se guarda la IP ni la ubicación.
- Las fotos son evidencia para la moderación y **no se publican** (pueden tener
  placas o caras).

## Stack

Phoenix 1.8 + LiveView, Postgres con PostGIS (distancias), Tailwind,
MapLibre GL con mapa base de OpenStreetMap servido por
[OpenFreeMap](https://openfreemap.org) (gratis, sin llave).

## Correr en local

Requisitos: Elixir 1.19+, Erlang/OTP 28, Node (solo para instalar MapLibre) y
Docker para la base (Postgres 16 con PostGIS).

```sh
docker compose up -d   # Postgres + PostGIS en localhost:5432
mix setup        # deps, base de datos, datos de ejemplo y assets
mix phx.server   # http://localhost:4000
```

`mix setup` carga **gasolineras ficticias** (marca "Ejemplo") y reportes de
ejemplo de 8 semanas para ver el mapa con datos. La moderación en desarrollo es
`admin` / `admin`.

```sh
mix test         # o mix precommit antes de abrir un PR
```

## Producción

Variables de entorno, además de las normales de Phoenix (`DATABASE_URL`,
`SECRET_KEY_BASE`, `PHX_HOST`):

| Variable | Para qué |
| --- | --- |
| `ADMIN_PASSWORD` | Contraseña de `/admin`. Sin ella, la moderación no abre. |
| `ADMIN_USER` | Usuario de `/admin` (por defecto `admin`). |
| `UPLOADS_DIR` | Carpeta persistente para las fotos (por defecto `/data/uploads`). |
| `CLIENT_IP_HEADER` | Header con la IP real si hay proxy, p. ej. `x-forwarded-for`. |
| `MAP_STYLE_URL` | Otro estilo de mapa MapLibre, si se quiere cambiar. |

La base necesita la extensión `postgis` (la migración la crea).

Antes de abrir al público hay que reemplazar las gasolineras de ejemplo por las
reales desde `/admin/gasolineras` (o desactivarlas).
