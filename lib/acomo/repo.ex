defmodule Acomo.Repo do
  use Ecto.Repo,
    otp_app: :acomo,
    adapter: Ecto.Adapters.Postgres
end
