defmodule NavBuddy2.Renderer.MobileDrawer do
  @moduledoc """
  Slide-out navigation dialog for small screens.

  Renders the full navigation tree (every sidebar, section and item, with
  children at any depth) in a modal dialog. It is opened by the top bar
  hamburger, which dispatches the `nav-buddy2:toggle-mobile-drawer` window
  event and points `aria-controls` at the dialog id (`<id>-drawer`).

  The dialog traps focus while open, locks page scroll, closes on Escape, on
  backdrop click, on the close button, when a link is followed and when a
  LiveView page load starts.

  It expects `sidebars` that are already permission-filtered by
  `NavBuddy2.Nav`; it does not filter anything itself.
  """

  use Phoenix.Component

  alias NavBuddy2.{Icon, Labels}
  alias NavBuddy2.Renderer.Shared

  attr(:id, :string, required: true)
  attr(:sidebars, :list, required: true)
  attr(:current_path, :string, default: nil)
  attr(:labels, :map, default: NavBuddy2.Labels.defaults())
  attr(:class, :any, default: nil)
  attr(:logo, :any, default: nil)
  attr(:brand, :list, default: [])

  def render(assigns) do
    assigns = assign(assigns, :drawer_id, Shared.dom_id(assigns.id, ["drawer"]))

    ~H"""
    <div
      x-data="{ open: false }"
      x-on:nav-buddy2:toggle-mobile-drawer.window="open = !open"
      x-on:nav-buddy2:close-drawer="open = false"
      x-on:phx:page-loading-start.window="open = false"
    >
      <div
        x-show="open"
        x-cloak
        x-transition.opacity
        class="fixed inset-0 z-40 bg-black/50"
        x-on:click="open = false"
        aria-hidden="true"
      >
      </div>

      <div
        id={@drawer_id}
        role="dialog"
        aria-modal="true"
        aria-label={Labels.t(@labels, :mobile_navigation)}
        x-show="open"
        x-cloak
        x-nb2-trap.noscroll="open"
        x-on:keydown.escape.prevent.stop="open = false"
        x-transition:enter="transition ease-out duration-300"
        x-transition:enter-start="-translate-x-full"
        x-transition:enter-end="translate-x-0"
        x-transition:leave="transition ease-in duration-200"
        x-transition:leave-start="translate-x-0"
        x-transition:leave-end="-translate-x-full"
        class={[
          "fixed inset-y-0 left-0 z-50 w-80 max-w-[85vw] bg-base-100 shadow-2xl flex flex-col",
          @class
        ]}
      >
        <div class="flex items-center justify-between gap-2 p-3 border-b border-base-300">
          <div class="flex items-center gap-2 min-w-0">
            <%= cond do %>
              <% @brand != [] -> %>
                <%= render_slot(@brand) %>
              <% @logo -> %>
                <%= @logo %>
              <% true -> %>
                <span class="size-8 rounded-lg bg-primary text-primary-content grid place-items-center text-xs font-bold">NB</span>
            <% end %>
          </div>
          <button
            type="button"
            class="btn btn-ghost btn-square size-10"
            aria-label={Labels.t(@labels, :close_menu)}
            data-nb2-autofocus
            x-on:click="open = false"
          >
            <Icon.icon name="hero-x-mark" class="size-5" />
          </button>
        </div>

        <nav
          aria-label={Labels.t(@labels, :mobile_navigation)}
          class="flex-1 overflow-y-auto p-3 space-y-5"
        >
          <div :for={{sidebar, si} <- Enum.with_index(@sidebars)}>
            <h2 class="flex items-center gap-2 px-2 mb-1 text-xs font-semibold text-base-content/60">
              <Icon.icon :if={sidebar.icon} name={sidebar.icon} class="size-4 shrink-0" />
              <span><%= sidebar.title %></span>
            </h2>

            <div :for={{section, ci} <- Enum.with_index(sidebar.sections)} class="mb-2">
              <h3
                :if={section.title}
                class="px-2 pt-2 pb-1 text-xs font-medium text-base-content/50"
              >
                <%= section.title %>
              </h3>
              <ul class="space-y-0.5">
                <.tree_item
                  :for={{item, ii} <- Enum.with_index(section.items)}
                  item={item}
                  path={[si, ci, ii]}
                  base={@id}
                  current_path={@current_path}
                  labels={@labels}
                />
              </ul>
            </div>
          </div>
        </nav>
      </div>
    </div>
    """
  end

  attr(:item, :map, required: true)
  attr(:path, :list, required: true)
  attr(:base, :string, required: true)
  attr(:current_path, :string, default: nil)
  attr(:labels, :map, required: true)

  defp tree_item(assigns) do
    item = assigns.item

    assigns =
      assigns
      |> assign(:current?, Shared.current?(item, assigns.current_path))
      |> assign(:active?, Shared.active?(item, assigns.current_path))
      |> assign(:open?, Shared.open?(item, assigns.current_path))
      |> assign(:has_children?, item.children != [])
      |> assign(:children_id, Shared.dom_id(assigns.base, ["drawer", "children" | assigns.path]))

    ~H"""
    <li data-nb2-search={Shared.search_text(@item)}>
      <%= cond do %>
        <% @has_children? -> %>
          <div x-data="{ open: $el.dataset.nb2Open === 'true' }" data-nb2-open={to_string(@open?)}>
            <%= if @item.to do %>
              <div class="flex items-center gap-1">
                <Shared.nav_link
                  item={@item}
                  current={@current?}
                  labels={@labels}
                  class={["flex flex-1 min-w-0 items-center gap-3 min-h-10 px-3 rounded-lg text-sm" | Shared.row_class(@active?)]}
                  x-on:click="$dispatch('nav-buddy2:close-drawer')"
                >
                  <Icon.icon :if={@item.icon} name={@item.icon} class="size-5 shrink-0" />
                  <span class="flex-1 truncate"><%= @item.label %></span>
                  <Shared.badge item={@item} />
                </Shared.nav_link>
                <button
                  type="button"
                  class="btn btn-ghost btn-square size-10 shrink-0"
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
                class={["flex w-full items-center gap-3 min-h-10 px-3 rounded-lg text-sm text-left" | Shared.row_class(@active?)]}
                aria-label={Labels.t(@labels, :toggle_children, @item.label)}
                aria-expanded={to_string(@open?)}
                x-bind:aria-expanded="String(open)"
                aria-controls={@children_id}
                x-on:click="open = !open"
              >
                <Icon.icon :if={@item.icon} name={@item.icon} class="size-5 shrink-0" />
                <span class="flex-1 truncate"><%= @item.label %></span>
                <Shared.badge item={@item} />
                <Icon.icon name="hero-chevron-down" class="size-4 shrink-0 nb2-chevron" />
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
                <ul class="ml-4 pl-2 border-l border-base-300 space-y-0.5">
                  <.tree_item
                    :for={{child, idx} <- Enum.with_index(@item.children)}
                    item={child}
                    path={@path ++ [idx]}
                    base={@base}
                    current_path={@current_path}
                    labels={@labels}
                  />
                </ul>
              </div>
            </div>
          </div>
        <% @item.to -> %>
          <Shared.nav_link
            item={@item}
            current={@current?}
            labels={@labels}
            class={["flex items-center gap-3 min-h-10 px-3 rounded-lg text-sm" | Shared.row_class(@active?)]}
            x-on:click="$dispatch('nav-buddy2:close-drawer')"
          >
            <Icon.icon :if={@item.icon} name={@item.icon} class="size-5 shrink-0" />
            <span class="flex-1 truncate"><%= @item.label %></span>
            <Shared.badge item={@item} />
          </Shared.nav_link>
        <% true -> %>
          <span class="flex items-center gap-3 min-h-10 px-3 text-sm text-base-content/60">
            <Icon.icon :if={@item.icon} name={@item.icon} class="size-5 shrink-0" />
            <span class="flex-1 truncate"><%= @item.label %></span>
            <Shared.badge item={@item} />
          </span>
      <% end %>
    </li>
    """
  end
end
