import Config

# Configure your database
#
# The MIX_TEST_PARTITION environment variable can be used
# to provide built-in test partitioning in CI environment.
# Run `mix help test` for more information.
config :acomo, Acomo.Repo,
  username: "postgres",
  password: "postgres",
  hostname: "localhost",
  database: "acomo_test#{System.get_env("MIX_TEST_PARTITION")}",
  pool: Ecto.Adapters.SQL.Sandbox,
  pool_size: System.schedulers_online() * 2

# We don't run a server during test. If one is required,
# you can enable the server option below.
config :acomo, AcomoWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4002],
  secret_key_base: "zOdpmvJ6pHnhfYsaq9i/VZdMdkPH99aSNcBde5dGGzSAlwY7iVVImzvvpfyMqP9j",
  server: false

# Print only warnings and errors during test
config :logger, level: :warning

# Initialize plugs at runtime for faster test compilation
config :phoenix, :plug_init_mode, :runtime

# Enable helpful, but potentially expensive runtime checks
config :phoenix_live_view,
  enable_expensive_runtime_checks: true

# Sort query params output of verified routes for robust url comparisons
config :phoenix,
  sort_verified_routes_query_params: true

config :acomo, :admin, username: "admin", password: "secreto"
config :acomo, :uploads_dir, Path.expand("../tmp/test_uploads", __DIR__)
