# A real LiveView mounted from a router, to test NavBuddy2.Hooks and the nav
# the way an app uses them: dead render, live mount, then live navigation.

Application.put_env(:nav_buddy2, NavBuddy2.IntegrationTest.Endpoint,
  secret_key_base: String.duplicate("nav_buddy2", 8),
  live_view: [signing_salt: "nav_buddy2_test"],
  server: false
)

defmodule NavBuddy2.IntegrationTest.Navigation do
  alias NavBuddy2.{Item, Section, Sidebar}

  def sidebars do
    [
      %Sidebar{
        id: :home,
        title: "Home",
        icon: "hero-home",
        sections: [
          %Section{
            title: "Overview",
            items: [
              %Item{label: "Dashboard", to: "/", exact: true},
              %Item{
                label: "Projects",
                children: [
                  %Item{
                    label: "Archived",
                    to: "/projects/archived",
                    children: [%Item{label: "2025", to: "/projects/archived/2025"}]
                  }
                ]
              }
            ]
          }
        ]
      },
      %Sidebar{
        id: :settings,
        title: "Settings",
        icon: "hero-cog-6-tooth",
        position: :bottom,
        sections: [
          %Section{title: "Account", items: [%Item{label: "Profile", to: "/settings/profile"}]}
        ]
      }
    ]
  end
end

defmodule NavBuddy2.IntegrationTest.PageLive do
  use Phoenix.LiveView

  # No handle_params/3 on purpose: the hook must set @current_path without one.
  def mount(_params, _session, socket), do: {:ok, socket}

  def render(assigns) do
    ~H"""
    <NavBuddy2.Nav.nav
      sidebars={NavBuddy2.IntegrationTest.Navigation.sidebars()}
      current_path={@current_path}
    >
      <p id="page-content">Path: <%= @current_path %></p>
      <.link id="patch-profile" patch="/settings/profile?tab=1">Profile</.link>
    </NavBuddy2.Nav.nav>
    """
  end
end

defmodule NavBuddy2.IntegrationTest.PatchLive do
  use Phoenix.LiveView

  # LiveView 0.20 requires handle_params/3 on a view that receives live
  # patches (1.x does not); the hook still sets @current_path before it runs.
  def mount(_params, _session, socket), do: {:ok, socket}
  def handle_params(_params, _uri, socket), do: {:noreply, socket}
  def render(assigns), do: NavBuddy2.IntegrationTest.PageLive.render(assigns)
end

defmodule NavBuddy2.IntegrationTest.Router do
  use Phoenix.Router
  import Phoenix.LiveView.Router

  pipeline :browser do
    plug(:fetch_session)
  end

  scope "/", NavBuddy2.IntegrationTest do
    pipe_through(:browser)

    live_session :nav, on_mount: [NavBuddy2.Hooks] do
      live("/", PatchLive)
      live("/projects/archived/2025", PageLive)
      live("/settings/profile", PatchLive)
    end
  end
end

defmodule NavBuddy2.IntegrationTest.Endpoint do
  use Phoenix.Endpoint, otp_app: :nav_buddy2

  @session_options [store: :cookie, key: "_nav_buddy2", signing_salt: "nav_buddy2"]

  socket("/live", Phoenix.LiveView.Socket, websocket: [connect_info: [session: @session_options]])

  plug(Plug.Session, @session_options)
  plug(NavBuddy2.IntegrationTest.Router)
end

defmodule NavBuddy2.IntegrationTest do
  use ExUnit.Case, async: true

  import Phoenix.ConnTest, only: [build_conn: 0, get: 2, html_response: 2]
  import Phoenix.LiveViewTest

  @endpoint NavBuddy2.IntegrationTest.Endpoint

  setup_all do
    start_supervised!(@endpoint)
    :ok
  end

  defp current_links(html) do
    html
    |> LazyHTML.from_fragment()
    |> LazyHTML.query(~s(a[aria-current="page"]))
    |> LazyHTML.attribute("href")
    |> Enum.uniq()
  end

  test "the dead render already knows the current path" do
    html = build_conn() |> get("/projects/archived/2025") |> html_response(200)

    assert html =~ "Path: /projects/archived/2025"
    assert current_links(html) == ["/projects/archived/2025"]
  end

  test "the live render knows the current path and renders the page once" do
    {:ok, view, html} = live(build_conn(), "/projects/archived/2025")

    assert html =~ "Path: /projects/archived/2025"
    assert has_element?(view, "#page-content")

    assert html |> LazyHTML.from_fragment() |> LazyHTML.query("#page-content") |> Enum.count() ==
             1
  end

  test "live navigation updates the current path and the active link" do
    {:ok, view, _html} = live(build_conn(), "/")

    assert current_links(render(view)) == ["/"]

    view |> element("#patch-profile") |> render_click()
    assert_patch(view, "/settings/profile?tab=1")

    html = render(view)
    assert html =~ "Path: /settings/profile"
    assert current_links(html) == ["/settings/profile"]
  end

  test "the hook sets nil and attaches nothing when the view is not mounted from the router" do
    socket = %Phoenix.LiveView.Socket{}
    assert {:cont, socket} = NavBuddy2.Hooks.on_mount(:default, %{}, %{}, socket)
    assert socket.assigns.current_path == nil
  end
end
