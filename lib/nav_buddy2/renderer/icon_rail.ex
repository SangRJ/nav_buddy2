defmodule NavBuddy2.Renderer.IconRail do
  @moduledoc """
  Renders the vertical icon rail of the sidebar layout: the brand at the top,
  one icon per sidebar (`:top` sidebars, a spacer, then `:bottom` sidebars).

    * a sidebar that is a single link (see `NavBuddy2.Active.simple_link_path/1`)
      renders as a plain icon link;
    * any other sidebar renders an icon button. When the detail panel is
      expanded it switches the panel to that sidebar; when the panel is
      collapsed it opens a flyout menu next to the rail.

  Expects sidebars that are already permission-filtered by `NavBuddy2.Nav`.
  Labels, ids and paths are never placed in Alpine expressions: the sidebar
  id travels in `data-nb2-sidebar-id`.
  """

  use Phoenix.Component

  alias NavBuddy2.{Active, Icon, Labels}
  alias NavBuddy2.Renderer.Shared

  attr(:id, :string, required: true, doc: "Root id; prefix for generated ids")
  attr(:sidebars, :list, required: true, doc: "Permission-filtered sidebars")
  attr(:active_sidebar_id, :string, default: "", doc: "Sidebar shown in the panel")
  attr(:current_path, :string, default: nil)
  attr(:labels, :map, default: NavBuddy2.Labels.defaults())
  attr(:class, :any, default: nil)
  attr(:logo, :any, default: nil)
  attr(:brand, :list, default: [])

  def render(assigns) do
    indexed = Enum.with_index(assigns.sidebars)

    assigns =
      assigns
      |> assign(:top, Enum.filter(indexed, fn {s, _} -> s.position != :bottom end))
      |> assign(:bottom, Enum.filter(indexed, fn {s, _} -> s.position == :bottom end))

    ~H"""
    <nav
      data-nb2-rail
      aria-label={Labels.t(@labels, :section_navigation)}
      class={[
        "w-16 h-full bg-base-100 border-r border-base-300 flex flex-col items-center py-3 gap-1",
        @class
      ]}
    >
      <div class="mb-2 min-h-10 flex items-center justify-center">
        <%= if @brand != [] do %>
          <%= render_slot(@brand) %>
        <% else %>
          <%= if @logo do %>
            <%= @logo %>
          <% else %>
            <span class="size-8 rounded-lg bg-primary text-primary-content grid place-items-center text-xs font-bold">NB</span>
          <% end %>
        <% end %>
      </div>

      <.rail_entry
        :for={{sidebar, index} <- @top}
        sidebar={sidebar}
        index={index}
        root_id={@id}
        current_path={@current_path}
        labels={@labels}
      />

      <div class="flex-1"></div>

      <.rail_entry
        :for={{sidebar, index} <- @bottom}
        sidebar={sidebar}
        index={index}
        root_id={@id}
        current_path={@current_path}
        labels={@labels}
      />
    </nav>
    """
  end

  attr(:sidebar, :any, required: true)
  attr(:index, :integer, required: true)
  attr(:root_id, :string, required: true)
  attr(:current_path, :string, default: nil)
  attr(:labels, :map, required: true)

  defp rail_entry(assigns) do
    sidebar = assigns.sidebar
    simple_path = Active.simple_link_path(sidebar)

    assigns =
      assigns
      |> assign(:active?, Active.sidebar_active?(sidebar, assigns.current_path))
      |> assign(:simple_item, if(simple_path, do: simple_item(sidebar)))
      |> assign(:flyout_id, Shared.dom_id(assigns.root_id, ["rail", "flyout", assigns.index]))

    ~H"""
    <div class="tooltip tooltip-right" data-tip={@sidebar.title}>
      <%= if @simple_item do %>
        <Shared.nav_link
          item={@simple_item}
          current={Shared.current?(@simple_item, @current_path)}
          labels={@labels}
          aria-label={@sidebar.title}
          class={["nb2-wiggle", button_class(@active?)]}
        >
          <Icon.icon :if={@sidebar.icon} name={@sidebar.icon} class="size-5" />
        </Shared.nav_link>
      <% else %>
        <div
          x-data="nb2Flyout"
          x-on:keydown.escape="close(true)"
          x-on:click.outside="close()"
          x-effect="if (!$store.nav.sidebarCollapsed) open = false"
        >
          <button
            type="button"
            x-ref="button"
            class={["nb2-wiggle", button_class(@active?)]}
            data-nb2-sidebar-id={to_string(@sidebar.id)}
            aria-label={@sidebar.title}
            aria-controls={@flyout_id}
            aria-current={if @active?, do: "true"}
            x-bind:aria-expanded="$store.nav.sidebarCollapsed ? String(open) : null"
            x-bind:aria-pressed="$store.nav.sidebarCollapsed ? null : String($store.nav.activeSidebarId === $el.dataset.nb2SidebarId)"
            x-bind:class="!$store.nav.sidebarCollapsed && $store.nav.activeSidebarId === $el.dataset.nb2SidebarId ? 'ring-2 ring-primary/40' : ''"
            x-on:click="$store.nav.sidebarCollapsed ? toggle() : $store.nav.showSidebar($el.dataset.nb2SidebarId)"
          >
            <Icon.icon :if={@sidebar.icon} name={@sidebar.icon} class="size-5" />
          </button>

          <div
            x-ref="panel"
            id={@flyout_id}
            x-show="open"
            x-cloak
            class="fixed z-50"
            x-bind:style="{ left: left + 'px', top: top + 'px' }"
            x-transition.opacity
          >
            <ul
              class="menu bg-base-200 rounded-box shadow-lg border border-base-300 w-72 max-h-[70vh] overflow-y-auto flex-nowrap p-2"
              aria-label={@sidebar.title}
            >
              <li class="menu-title"><%= @sidebar.title %></li>
              <%= for {section, section_index} <- Enum.with_index(@sidebar.sections) do %>
                <li :if={section.title} class="menu-title"><%= section.title %></li>
                <.flyout_item
                  :for={{item, item_index} <- Enum.with_index(section.items)}
                  item={item}
                  path={[@index, section_index, item_index]}
                  root_id={@root_id}
                  current_path={@current_path}
                  labels={@labels}
                />
              <% end %>
            </ul>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  attr(:item, :any, required: true)
  attr(:path, :list, required: true)
  attr(:root_id, :string, required: true)
  attr(:current_path, :string, default: nil)
  attr(:labels, :map, required: true)

  defp flyout_item(assigns) do
    item = assigns.item

    assigns =
      assigns
      |> assign(:current?, Shared.current?(item, assigns.current_path))
      |> assign(:active?, Shared.active?(item, assigns.current_path))
      |> assign(:has_children?, item.children != [])
      |> assign(:open?, Shared.open?(item, assigns.current_path))
      |> assign(:children_id, Shared.dom_id(assigns.root_id, ["rail", "children" | assigns.path]))

    ~H"""
    <li :if={!@has_children?}>
      <Shared.nav_link
        :if={@item.to}
        item={@item}
        current={@current?}
        labels={@labels}
        class={link_class(@active?)}
        x-on:click="close()"
      >
        <Icon.icon :if={@item.icon} name={@item.icon} class="size-5 shrink-0" />
        <span class="flex-1 truncate"><%= @item.label %></span>
        <Shared.badge item={@item} />
      </Shared.nav_link>
      <span :if={!@item.to} class="menu-title"><%= @item.label %></span>
    </li>
    <li :if={@has_children?}>
      <div x-data="{ open: $el.dataset.nb2Open === 'true' }" data-nb2-open={to_string(@open?)}>
        <%= if @item.to do %>
          <div class="flex items-center gap-1">
            <Shared.nav_link
              item={@item}
              current={@current?}
              labels={@labels}
              class={[link_class(@active?), "flex-1 min-w-0"]}
              x-on:click="close()"
            >
              <Icon.icon :if={@item.icon} name={@item.icon} class="size-5 shrink-0" />
              <span class="flex-1 truncate"><%= @item.label %></span>
              <Shared.badge item={@item} />
            </Shared.nav_link>
            <button
              type="button"
              class="flex items-center justify-center size-9 rounded-lg hover:bg-base-300 shrink-0"
              aria-label={Labels.t(@labels, :toggle_children, @item.label)}
              aria-expanded={to_string(@open?)}
              x-bind:aria-expanded="String(open)"
              aria-controls={@children_id}
              x-on:click="open = !open"
            >
              <Icon.icon name="hero-chevron-down" class="size-4 nb2-chevron" />
            </button>
          </div>
        <% else %>
          <button
            type="button"
            class={[link_class(@active?), "w-full text-left"]}
            aria-expanded={to_string(@open?)}
            x-bind:aria-expanded="String(open)"
            aria-controls={@children_id}
            x-on:click="open = !open"
          >
            <Icon.icon :if={@item.icon} name={@item.icon} class="size-5 shrink-0" />
            <span class="flex-1 truncate"><%= @item.label %></span>
            <Shared.badge item={@item} />
            <Icon.icon name="hero-chevron-down" class="size-4 nb2-chevron" />
          </button>
        <% end %>
        <div
          id={@children_id}
          class="nb2-collapse"
          data-open={to_string(@open?)}
          x-bind:data-open="String(open)"
          inert={!@open?}
          x-bind:inert="!open"
        >
          <div>
            <ul class="ml-3 pl-2 border-l border-base-300 flex flex-col gap-0.5">
              <.flyout_item
                :for={{child, child_index} <- Enum.with_index(@item.children)}
                item={child}
                path={@path ++ [child_index]}
                root_id={@root_id}
                current_path={@current_path}
                labels={@labels}
              />
            </ul>
          </div>
        </div>
      </div>
    </li>
    """
  end

  defp simple_item(%{sections: [%{items: [item]}]}), do: item

  defp button_class(active?) do
    [
      "size-10 flex items-center justify-center rounded-lg transition-colors cursor-pointer",
      if(active?,
        do: "bg-primary text-primary-content shadow-sm",
        else: "text-base-content/60 hover:bg-base-200 hover:text-base-content"
      )
    ]
  end

  defp link_class(active?) do
    ["flex items-center gap-2 min-h-9 px-2 py-1.5 rounded-lg" | Shared.row_class(active?)]
  end
end
