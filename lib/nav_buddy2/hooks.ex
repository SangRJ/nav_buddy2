defmodule NavBuddy2.Hooks do
  @moduledoc """
  LiveView `on_mount` hook that keeps `@current_path` up to date, so the nav
  can highlight the active page without any per-LiveView code.

  Add it to your `live_session` in the router:

      live_session :default, on_mount: [NavBuddy2.Hooks] do
        live "/", HomeLive
        ...
      end

  Then pass the assign to the component in your layout:

      <NavBuddy2.Nav.nav sidebars={MyAppWeb.Navigation.sidebars()}
                         current_user={@current_user}
                         current_path={@current_path}>

  The hook attaches a `handle_params` hook, which runs on the first (dead)
  render and on every live navigation, and assigns the URL's path (without the
  query string) to `:current_path`.

  LiveViews that are not mounted from the router (for example with
  `live_render/3`) have no URL: they get `@current_path` set to `nil`.

  The nav's UI state (active sidebar, collapsed sidebar, layout) lives on the
  client, so LiveViews do not need any `handle_event` clauses for the nav.
  """

  import Phoenix.Component, only: [assign: 3]
  import Phoenix.LiveView, only: [attach_hook: 4]

  @doc false
  def on_mount(:default, _params, _session, socket) do
    socket = assign(socket, :current_path, nil)

    # LiveView only allows handle_params hooks on views mounted at the router.
    if socket.router do
      {:cont,
       attach_hook(socket, :nav_buddy2_current_path, :handle_params, &assign_current_path/3)}
    else
      {:cont, socket}
    end
  end

  defp assign_current_path(_params, uri, socket) do
    {:cont, assign(socket, :current_path, URI.parse(uri).path)}
  end
end
