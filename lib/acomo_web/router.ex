defmodule AcomoWeb.Router do
  use AcomoWeb, :router

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {AcomoWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
  end

  pipeline :api do
    plug :accepts, ["json"]
  end

  pipeline :admin do
    plug AcomoWeb.AdminAuth
  end

  scope "/", AcomoWeb do
    pipe_through :browser

    live_session :public do
      live "/", HomeLive
      live "/reportar", ReportLive
      live "/barato", CheapestLive
      live "/semanal", WeeklyLive
    end
  end

  scope "/admin", AcomoWeb do
    pipe_through [:browser, :admin]

    get "/fotos/:name", PhotoController, :show

    live_session :admin do
      live "/", Admin.ReportsLive
      live "/gasolineras", Admin.StationsLive
    end
  end

  # Other scopes may use custom stacks.
  # scope "/api", AcomoWeb do
  #   pipe_through :api
  # end

  # Enable LiveDashboard in development
  if Application.compile_env(:acomo, :dev_routes) do
    # If you want to use the LiveDashboard in production, you should put
    # it behind authentication and allow only admins to access it.
    # If your application does not have an admins-only section yet,
    # you can use Plug.BasicAuth to set up some basic authentication
    # as long as you are also using SSL (which you should anyway).
    import Phoenix.LiveDashboard.Router

    scope "/dev" do
      pipe_through :browser

      live_dashboard "/dashboard", metrics: AcomoWeb.Telemetry
    end
  end
end
