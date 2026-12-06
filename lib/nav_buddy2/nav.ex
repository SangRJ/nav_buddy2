defmodule NavBuddy2.Nav do
  @moduledoc """
  The main navigation component and the single entry point for rendering.

      <NavBuddy2.Nav.nav
        sidebars={MyAppWeb.Navigation.sidebars()}
        current_user={@current_user}
        current_path={@current_path}
      >
        <%= @inner_content %>
      </NavBuddy2.Nav.nav>

  `@current_path` comes from the `NavBuddy2.Hooks` on_mount hook (LiveView)
  or `@conn.request_path` (controllers).

  ## Layouts

    * `"sidebar"` (default): icon rail + detail panel on large screens, a top
      bar with a slide-out drawer on small screens.
    * `"horizontal"`: a top bar with dropdown menus on every screen size.
    * `"auto"`: accepted for backwards compatibility; same as `"sidebar"`.

  The `layout` and `collapsed` attributes are the defaults. When the user
  switches layout or collapses the sidebar, the choice is stored in
  `localStorage` and wins on later visits. It is applied before first paint,
  so the page does not flash the default layout.

  ## How it renders

  The permission filter runs once per render and every renderer receives the
  filtered tree. The page content (`inner_block`) is rendered exactly once,
  inside a `<main>` element, and the layout is switched with CSS from the
  `data-nb2-layout` attribute, so LiveView keeps patching the page normally.

  UI state (active sidebar, collapsed sidebar, layout, open menus) lives in the
  Alpine store `$store.nav` on the client. LiveViews need no `handle_event`
  clauses for the nav.

  ## Slots

    * `brand`: logo or app name, shown in the rail, the top bar and the drawer.
      It is rendered in several places, so avoid `id`s inside it.
    * `user_menu`: account menu or avatar, shown at the right of the top bar.
    * `header_actions`: extra controls shown in the top bar, before search.
    * `sidebar_footer`: content pinned to the bottom of the detail panel.
  """

  use Phoenix.Component

  alias NavBuddy2.Renderer.{IconRail, Sidebar, Horizontal, MobileDrawer, CommandPalette}
  alias NavBuddy2.{Active, Labels, Resolver}

  # Applies the stored layout before the rest of the nav is parsed, so the
  # first paint already uses the user's choice. Keep in sync with
  # assets/nav_buddy2.js (STORAGE_KEY and the preference names).
  @prefs_script ~S"""
  (function(r){try{var p=JSON.parse(localStorage.getItem("nav_buddy2_preferences")||"{}");if(p.layout==="sidebar"||p.layout==="horizontal")r.setAttribute("data-nb2-layout",p.layout);if(typeof p.sidebarCollapsed==="boolean")r.setAttribute("data-nb2-collapsed",String(p.sidebarCollapsed))}catch(e){}})(document.currentScript.parentNode);
  """

  attr(:sidebars, :list, required: true, doc: "List of `NavBuddy2.Sidebar` structs")

  attr(:current_user, :any,
    default: nil,
    doc: "Current user, passed to the permission resolver"
  )

  attr(:current_path, :string,
    default: nil,
    doc: "Current request path, used to highlight the active page"
  )

  attr(:layout, :string,
    default: "sidebar",
    values: ~w(sidebar horizontal auto),
    doc: "Default layout until the user picks one"
  )

  attr(:collapsed, :boolean,
    default: false,
    doc: "Whether the detail panel starts collapsed until the user picks"
  )

  attr(:active_sidebar_id, :any,
    default: nil,
    doc: "Sidebar to show in the detail panel. Defaults to the one containing the current page"
  )

  attr(:searchable, :boolean, default: true, doc: "Show the filter input in the detail panel")
  attr(:command_palette, :boolean, default: true, doc: "Enable the ⌘K / Ctrl+K command palette")
  attr(:layout_switcher, :boolean, default: true, doc: "Show the layout toggle in the top bar")

  attr(:rail, :any,
    default: :auto,
    doc: "Show the icon rail: `true`, `false`, or `:auto` (only with two or more sidebars)"
  )

  attr(:labels, :map, default: %{}, doc: "Text overrides, see `NavBuddy2.Labels`")
  attr(:id, :string, default: "nav-buddy2-root", doc: "DOM id of the root element")
  attr(:csp_nonce, :string, default: nil, doc: "Nonce for the inline preference script (CSP)")

  attr(:class, :string, default: "", doc: "Additional CSS classes for the root container")
  attr(:main_class, :string, default: "", doc: "Additional CSS classes for the `<main>` element")
  attr(:sidebar_class, :string, default: "", doc: "Additional CSS classes for the detail panel")
  attr(:rail_class, :string, default: "", doc: "Additional CSS classes for the icon rail")
  attr(:horizontal_class, :string, default: "", doc: "Additional CSS classes for the top bar")

  attr(:logo, :any, default: nil, doc: "Deprecated: use the `brand` slot")

  slot(:inner_block, doc: "Page content, rendered once inside `<main>`")
  slot(:brand, doc: "Logo or app name")
  slot(:user_menu, doc: "Account menu or avatar")
  slot(:header_actions, doc: "Extra controls in the top bar")
  slot(:sidebar_footer, doc: "Content at the bottom of the detail panel")

  def nav(assigns) do
    sidebars = Resolver.filter(assigns.sidebars, assigns.current_user)
    match = Active.find_active(sidebars, assigns.current_path)
    path_sidebar_id = with {sidebar, _trail} <- match, do: sidebar.id

    active_id =
      valid_id(sidebars, assigns.active_sidebar_id) || path_sidebar_id ||
        case sidebars do
          [first | _] -> first.id
          [] -> nil
        end

    show_rail =
      case assigns.rail do
        :auto -> length(sidebars) > 1
        value -> value == true
      end

    assigns =
      assigns
      |> assign(:sidebars, sidebars)
      |> assign(:layout, if(assigns.layout == "horizontal", do: "horizontal", else: "sidebar"))
      |> assign(:active_sidebar_id, id_string(active_id))
      |> assign(:path_sidebar_id, id_string(path_sidebar_id))
      |> assign(:breadcrumbs, Active.breadcrumbs(sidebars, assigns.current_path))
      |> assign(:show_rail, show_rail)
      |> assign(:labels, Labels.merge(assigns.labels))
      |> assign(:main_id, assigns.id <> "-main")
      |> assign(:prefs_script, Phoenix.HTML.raw(@prefs_script))

    ~H"""
    <div
      id={@id}
      class={["nb2", @class]}
      data-nb2-root
      data-nb2-layout={@layout}
      data-nb2-collapsed={to_string(@collapsed)}
      data-nb2-active-sidebar={@path_sidebar_id}
      data-nb2-default-sidebar={@active_sidebar_id}
      x-data
      x-bind:data-nb2-layout="$store.nav.layout"
      x-bind:data-nb2-collapsed="String($store.nav.sidebarCollapsed)"
    >
      <script nonce={@csp_nonce}><%= @prefs_script %></script>

      <a
        href={"#" <> @main_id}
        class="sr-only focus:not-sr-only focus:fixed focus:top-2 focus:left-2 focus:z-[100] btn btn-sm btn-primary"
      >
        <%= Labels.t(@labels, :skip_to_content) %>
      </a>

      <div class="flex min-h-screen">
        <div class="nb2-side flex shrink-0 sticky top-0 h-screen z-20">
          <IconRail.render
            :if={@show_rail}
            id={@id}
            sidebars={@sidebars}
            active_sidebar_id={@active_sidebar_id}
            current_path={@current_path}
            labels={@labels}
            class={@rail_class}
            logo={@logo}
            brand={@brand}
          />
          <Sidebar.render
            id={@id}
            sidebars={@sidebars}
            active_sidebar_id={@active_sidebar_id}
            current_path={@current_path}
            searchable={@searchable}
            labels={@labels}
            class={@sidebar_class}
            footer={@sidebar_footer}
          />
        </div>

        <div class="flex-1 min-w-0 flex flex-col">
          <Horizontal.render
            id={@id}
            sidebars={@sidebars}
            current_path={@current_path}
            breadcrumbs={@breadcrumbs}
            labels={@labels}
            class={@horizontal_class}
            logo={@logo}
            brand={@brand}
            actions={@header_actions}
            user_menu={@user_menu}
            command_palette={@command_palette}
            layout_switcher={@layout_switcher}
          />

          <main id={@main_id} tabindex="-1" class={["flex-1 min-w-0 focus:outline-none", @main_class]}>
            <%= render_slot(@inner_block) %>
          </main>
        </div>
      </div>

      <MobileDrawer.render
        id={@id}
        sidebars={@sidebars}
        current_path={@current_path}
        labels={@labels}
        logo={@logo}
        brand={@brand}
      />

      <CommandPalette.render :if={@command_palette} id={@id} sidebars={@sidebars} labels={@labels} />
    </div>
    """
  end

  defp valid_id(_sidebars, nil), do: nil

  defp valid_id(sidebars, id) do
    wanted = to_string(id)

    Enum.find_value(sidebars, fn sidebar -> if to_string(sidebar.id) == wanted, do: sidebar.id end)
  end

  defp id_string(nil), do: ""
  defp id_string(id), do: to_string(id)
end
