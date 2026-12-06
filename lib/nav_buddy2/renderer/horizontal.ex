defmodule NavBuddy2.Renderer.Horizontal do
  @moduledoc """
  The single top bar, rendered once above `<main>` for every layout.

  Pieces are shown or hidden with CSS hooks driven by the layout stored in
  `$store.nav`: `nb2-when-sidebar` pieces (collapse toggle, breadcrumbs) only
  show in the desktop sidebar layout, `nb2-when-topnav` pieces (hamburger,
  brand, dropdown menu) show in the horizontal layout and on small screens.

  Expects `sidebars` that were already permission-filtered by
  `NavBuddy2.Nav`; it never filters them itself.
  """
  use Phoenix.Component

  alias NavBuddy2.{Active, Icon, Labels}
  alias NavBuddy2.Renderer.Shared

  attr(:id, :string, required: true)
  attr(:sidebars, :list, required: true)
  attr(:current_path, :string, default: nil)

  attr(:breadcrumbs, :list,
    default: [],
    doc: "From `NavBuddy2.Active.breadcrumbs/2`: maps with :label, :to and :current"
  )

  attr(:labels, :map, default: NavBuddy2.Labels.defaults())
  attr(:class, :any, default: nil)
  attr(:logo, :any, default: nil)
  attr(:brand, :list, default: [])
  attr(:actions, :list, default: [])
  attr(:user_menu, :list, default: [])
  attr(:command_palette, :boolean, default: true)
  attr(:layout_switcher, :boolean, default: true)

  def render(assigns) do
    assigns =
      assign(assigns, :crumbs, Enum.with_index(assigns.breadcrumbs))
      |> assign(:last_crumb, length(assigns.breadcrumbs) - 1)

    ~H"""
    <header class={["sticky top-0 z-30 bg-base-100/90 backdrop-blur border-b border-base-300", @class]}>
      <div class="flex items-center gap-2 min-h-14 px-3 sm:px-4">
        <div class="nb2-when-sidebar flex items-center gap-2 min-w-0">
          <button
            type="button"
            class="btn btn-ghost btn-sm btn-square"
            aria-controls={Shared.dom_id(@id, ["panel"])}
            aria-expanded="true"
            x-bind:aria-expanded="String(!$store.nav.sidebarCollapsed)"
            data-label-expand={Labels.t(@labels, :expand_sidebar)}
            data-label-collapse={Labels.t(@labels, :collapse_sidebar)}
            aria-label={Labels.t(@labels, :collapse_sidebar)}
            x-bind:aria-label="$store.nav.sidebarCollapsed ? $el.dataset.labelExpand : $el.dataset.labelCollapse"
            x-on:click="$store.nav.toggleSidebar()"
          >
            <span class="inline-flex transition-transform" x-bind:class="$store.nav.sidebarCollapsed ? 'rotate-180' : ''">
              <Icon.icon name="hero-chevron-left" class="size-5" />
            </span>
          </button>

          <nav :if={@breadcrumbs != []} aria-label={Labels.t(@labels, :breadcrumb)} class="min-w-0">
            <ol class="flex items-center gap-1 text-sm min-w-0">
              <li :for={{crumb, index} <- @crumbs} class="flex items-center gap-1 min-w-0">
                <Icon.icon :if={index > 0} name="hero-chevron-right" class="size-4 shrink-0 text-base-content/50" />
                <span :if={crumb[:current]} aria-current="page" class="font-semibold truncate"><%= crumb.label %></span>
                <.link
                  :if={!crumb[:current] and crumb.to}
                  navigate={crumb.to}
                  class={[
                    "hover:text-base-content truncate",
                    if(index == @last_crumb, do: "font-semibold", else: "text-base-content/70")
                  ]}
                ><%= crumb.label %></.link>
                <span :if={!crumb[:current] and !crumb.to} class="text-base-content/70 truncate"><%= crumb.label %></span>
              </li>
            </ol>
          </nav>
        </div>

        <div class="nb2-when-topnav flex items-center gap-2 min-w-0">
          <button
            type="button"
            class="btn btn-ghost btn-sm btn-square lg:hidden"
            aria-label={Labels.t(@labels, :open_menu)}
            aria-haspopup="dialog"
            aria-controls={Shared.dom_id(@id, ["drawer"])}
            x-on:click="$store.nav.toggleDrawer()"
          >
            <Icon.icon name="hero-bars-3" class="size-5" />
          </button>

          <div class="flex items-center shrink-0">
            <%= cond do %>
              <% @brand != [] -> %>
                <%= render_slot(@brand) %>
              <% @logo -> %>
                <%= @logo %>
              <% true -> %>
                <span class="size-8 rounded-lg bg-primary text-primary-content grid place-items-center text-xs font-bold">NB</span>
            <% end %>
          </div>

          <nav
            aria-label={Labels.t(@labels, :main_navigation)}
            class="hidden lg:flex"
            x-data="{ openMenu: null }"
            x-on:keydown.escape="openMenu = null"
          >
            <ul class="flex items-center gap-1">
              <li :for={{sidebar, index} <- Enum.with_index(@sidebars)} class="relative"
                  {dropdown_attrs(sidebar, index)}>
                <%= if Active.simple_link_path(sidebar) do %>
                  <% item = simple_item(sidebar) %>
                  <Shared.nav_link
                    item={item}
                    current={Shared.current?(item, @current_path)}
                    labels={@labels}
                    class={["btn btn-ghost btn-sm gap-2", Shared.row_class(Active.sidebar_active?(sidebar, @current_path))]}
                  >
                    <Icon.icon :if={sidebar.icon} name={sidebar.icon} class="size-5 shrink-0" />
                    <%= sidebar.title %>
                  </Shared.nav_link>
                <% else %>
                  <% menu_id = Shared.dom_id(@id, ["top", "menu", index]) %>
                  <button
                    type="button"
                    class={["btn btn-ghost btn-sm gap-2", Shared.row_class(Active.sidebar_active?(sidebar, @current_path))]}
                    aria-expanded="false"
                    x-bind:aria-expanded={"String(openMenu === #{index})"}
                    aria-controls={menu_id}
                    x-on:click={"openMenu = openMenu === #{index} ? null : #{index}"}
                  >
                    <Icon.icon :if={sidebar.icon} name={sidebar.icon} class="size-5 shrink-0" />
                    <%= sidebar.title %>
                    <Icon.icon name="hero-chevron-down" class="size-4 nb2-chevron" />
                  </button>
                  <div
                    id={menu_id}
                    x-show={"openMenu === #{index}"}
                    x-cloak
                    x-transition.opacity
                    class="absolute left-0 top-full mt-2 z-50"
                  >
                    <ul class="menu bg-base-200 rounded-box shadow-lg border border-base-300 w-64 p-2">
                      <%= for section <- sidebar.sections do %>
                        <li :if={section.title} class="menu-title"><%= section.title %></li>
                        <.menu_items items={section.items} current_path={@current_path} labels={@labels} />
                      <% end %>
                    </ul>
                  </div>
                <% end %>
              </li>
            </ul>
          </nav>
        </div>

        <div class="flex-1"></div>

        <div :if={@actions != []} class="flex items-center gap-2">
          <%= render_slot(@actions) %>
        </div>

        <button
          :if={@command_palette}
          type="button"
          class="btn btn-ghost btn-sm gap-2"
          x-on:click="$store.nav.openPalette()"
          aria-label={Labels.t(@labels, :search)}
          aria-keyshortcuts="Control+K Meta+K"
        >
          <Icon.icon name="hero-magnifying-glass" class="size-5" />
          <kbd class="kbd kbd-xs hidden sm:inline-flex" x-text="$store.nav.shortcutLabel">Ctrl K</kbd>
        </button>

        <button
          :if={@layout_switcher}
          type="button"
          class="hidden lg:inline-flex btn btn-ghost btn-sm btn-square"
          x-on:click="$store.nav.toggleLayout()"
          data-label-horizontal={Labels.t(@labels, :switch_to_horizontal)}
          data-label-sidebar={Labels.t(@labels, :switch_to_sidebar)}
          aria-label={Labels.t(@labels, :switch_to_horizontal)}
          x-bind:aria-label="$store.nav.layout === 'horizontal' ? $el.dataset.labelSidebar : $el.dataset.labelHorizontal"
        >
          <span x-show="$store.nav.layout === 'horizontal'" x-cloak class="contents">
            <Icon.icon name="hero-view-columns" class="size-5" />
          </span>
          <span x-show="$store.nav.layout !== 'horizontal'" class="contents">
            <Icon.icon name="hero-window" class="size-5" />
          </span>
        </button>

        <%= if @user_menu != [] do %>
          <%= render_slot(@user_menu) %>
        <% end %>
      </div>
    </header>
    """
  end

  # Escape closes the open dropdown, returns focus to its button, and clicking
  # elsewhere closes it. Only dropdown sidebars get these handlers.
  defp dropdown_attrs(sidebar, index) do
    if Active.simple_link_path(sidebar) do
      []
    else
      [
        {"x-on:click.outside", "if (openMenu === #{index}) openMenu = null"},
        {"x-on:keydown.escape.stop", "openMenu = null; $el.querySelector('button').focus()"}
      ]
    end
  end

  defp simple_item(%{sections: [%{items: [item]}]}), do: item

  attr(:items, :list, required: true)
  attr(:current_path, :string, default: nil)
  attr(:labels, :map, required: true)

  defp menu_items(assigns) do
    ~H"""
    <li :for={item <- @items}>
      <%= if item.to do %>
        <Shared.nav_link
          item={item}
          current={Shared.current?(item, @current_path)}
          labels={@labels}
          class={Shared.row_class(Shared.active?(item, @current_path))}
          x-on:click="openMenu = null"
        >
          <Icon.icon :if={item.icon} name={item.icon} class="size-5 shrink-0" />
          <span class="flex-1 truncate"><%= item.label %></span>
          <Shared.badge item={item} />
        </Shared.nav_link>
      <% else %>
        <span class={["flex items-center gap-2", Shared.row_class(Shared.active?(item, @current_path))]}>
          <Icon.icon :if={item.icon} name={item.icon} class="size-5 shrink-0" />
          <span class="flex-1 truncate"><%= item.label %></span>
          <Shared.badge item={item} />
        </span>
      <% end %>
      <ul :if={item.children != []}>
        <.menu_items items={item.children} current_path={@current_path} labels={@labels} />
      </ul>
    </li>
    """
  end
end
