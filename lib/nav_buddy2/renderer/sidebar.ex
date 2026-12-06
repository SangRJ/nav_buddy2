defmodule NavBuddy2.Renderer.Sidebar do
  @moduledoc """
  Renders the detail panel next to the icon rail (desktop sidebar layout).

  Every sidebar is rendered as its own `<nav>`; the client shows the one whose
  `data-nb2-sidebar` equals `$store.nav.activeSidebarId` and hides the rest, so
  switching sidebars needs no server round trip. A single filter input is shared
  by all sidebars and filters rows by their `data-nb2-search` text.

  Items with children use a local disclosure (link plus a separate toggle button
  when the item has a link, a single button otherwise), at any depth.

  Expects `sidebars` already permission-filtered by `NavBuddy2.Nav`. Internal:
  the public API is `NavBuddy2.Nav.nav/1`.
  """

  use Phoenix.Component

  alias NavBuddy2.{Icon, Labels}
  alias NavBuddy2.Renderer.Shared

  attr(:id, :string, required: true)
  attr(:sidebars, :list, required: true)
  attr(:active_sidebar_id, :string, default: "")
  attr(:current_path, :string, default: nil)
  attr(:searchable, :boolean, default: true)
  attr(:labels, :map, default: NavBuddy2.Labels.defaults())
  attr(:class, :any, default: nil)
  attr(:footer, :list, default: [])

  def render(assigns) do
    ~H"""
    <aside
      id={Shared.dom_id(@id, ["panel"])}
      class={["nb2-panel h-full bg-base-100 border-r border-base-300 overflow-hidden", @class]}
      aria-label={Labels.t(@labels, :section_navigation)}
    >
      <div x-data="nb2Filter" class="flex flex-col h-full">
        <div :if={@searchable} class="px-3 pt-3 shrink-0">
          <label class="input input-sm w-full flex items-center gap-2">
            <Icon.icon name="hero-magnifying-glass" class="size-4 opacity-50" />
            <input
              type="search"
              x-model="search"
              placeholder={Labels.t(@labels, :filter_placeholder)}
              aria-label={Labels.t(@labels, :filter)}
              x-on:keydown.escape="search = ''"
              class="grow"
            />
          </label>
        </div>

        <.sidebar_nav
          :for={{sidebar, si} <- Enum.with_index(@sidebars)}
          id={@id}
          sidebar={sidebar}
          index={si}
          active_sidebar_id={@active_sidebar_id}
          current_path={@current_path}
          labels={@labels}
        />

        <div :if={@footer != []} class="shrink-0 border-t border-base-300 p-3">
          <%= render_slot(@footer) %>
        </div>
      </div>
    </aside>
    """
  end

  attr(:id, :string, required: true)
  attr(:sidebar, :map, required: true)
  attr(:index, :integer, required: true)
  attr(:active_sidebar_id, :string, required: true)
  attr(:current_path, :string, default: nil)
  attr(:labels, :map, required: true)

  defp sidebar_nav(assigns) do
    sidebar_id = to_string(assigns.sidebar.id)
    base = Shared.dom_id(assigns.id, ["panel", assigns.index])
    all_items = Enum.flat_map(assigns.sidebar.sections, & &1.items)

    assigns =
      assigns
      |> assign(:sidebar_id, sidebar_id)
      |> assign(:base, base)
      |> assign(:title_id, base <> "-title")
      |> assign(:all_search, Shared.search_text_for(all_items))

    ~H"""
    <nav
      data-nb2-sidebar={@sidebar_id}
      aria-labelledby={@title_id}
      hidden={@sidebar_id != @active_sidebar_id}
      x-bind:hidden="$store.nav.activeSidebarId !== $el.dataset.nb2Sidebar"
      class="flex flex-col min-h-0 flex-1"
    >
      <h2 id={@title_id} class="px-4 pt-4 pb-2 text-lg font-semibold truncate shrink-0">
        <%= @sidebar.title %>
      </h2>
      <div class="flex-1 overflow-y-auto px-2 pb-4">
        <div
          :for={{section, sec_i} <- Enum.with_index(@sidebar.sections)}
          data-nb2-search={Shared.search_text_for(section.items)}
          x-show="matches($el.dataset.nb2Search)"
          class="mb-3"
        >
          <h3 :if={section.title} class="px-2 pt-2 pb-1 text-xs font-semibold text-base-content/60">
            <%= section.title %>
          </h3>
          <ul class="space-y-0.5">
            <.item_row
              :for={{item, item_i} <- Enum.with_index(section.items)}
              item={item}
              base={@base <> "-" <> to_string(sec_i)}
              path={[item_i]}
              current_path={@current_path}
              labels={@labels}
            />
          </ul>
        </div>
        <p
          data-nb2-search={@all_search}
          x-show="filtering && !matches($el.dataset.nb2Search)"
          x-cloak
          class="px-4 py-6 text-sm text-base-content/60"
        >
          <%= Labels.t(@labels, :no_results) %>
        </p>
      </div>
    </nav>
    """
  end

  attr(:item, :map, required: true)
  attr(:base, :string, required: true)
  attr(:path, :list, required: true)
  attr(:current_path, :string, default: nil)
  attr(:labels, :map, required: true)

  defp item_row(assigns) do
    item = assigns.item
    item_id = assigns.base <> "-" <> Enum.join(assigns.path, "-")

    assigns =
      assigns
      |> assign(:active?, Shared.active?(item, assigns.current_path))
      |> assign(:current?, Shared.current?(item, assigns.current_path))
      |> assign(:open?, Shared.open?(item, assigns.current_path))
      |> assign(:children_id, item_id <> "-children")
      |> assign(:has_children?, item.children != [])
      |> assign(:has_link?, is_binary(item.to))

    ~H"""
    <li data-nb2-search={Shared.search_text(@item)} x-show="matches($el.dataset.nb2Search)">
      <%= cond do %>
        <% @has_children? -> %>
          <div x-data="{ open: $el.dataset.nb2Open === 'true' }" data-nb2-open={to_string(@open?)}>
            <%= if @has_link? do %>
              <div class={[
                "flex items-center rounded-lg min-h-9",
                Shared.row_class(@active?)
              ]}>
                <Shared.nav_link
                  item={@item}
                  current={@current?}
                  labels={@labels}
                  class="flex flex-1 min-w-0 items-center gap-2 px-2 py-1.5 text-sm"
                >
                  <.row_content item={@item} />
                </Shared.nav_link>
                <.toggle_button item={@item} open?={@open?} children_id={@children_id} labels={@labels} />
              </div>
            <% else %>
              <button
                type="button"
                class={[
                  "flex w-full items-center gap-2 rounded-lg px-2 py-1.5 min-h-9 text-sm text-left",
                  Shared.row_class(@active?)
                ]}
                aria-expanded={to_string(@open?)}
                x-bind:aria-expanded="String(open || filtering)"
                aria-controls={@children_id}
                x-on:click="open = !open"
              >
                <.row_content item={@item} />
                <Icon.icon name="hero-chevron-down" class="size-4 shrink-0 nb2-chevron" />
              </button>
            <% end %>
            <div
              id={@children_id}
              class="nb2-collapse"
              data-open={to_string(@open?)}
              x-bind:data-open="String(open || filtering)"
              inert={!@open?}
              x-bind:inert="!(open || filtering)"
            >
              <div>
                <ul class="ml-4 mt-0.5 pl-2 border-l border-base-300 space-y-0.5">
                  <.item_row
                    :for={{child, i} <- Enum.with_index(@item.children)}
                    item={child}
                    base={@base}
                    path={@path ++ [i]}
                    current_path={@current_path}
                    labels={@labels}
                  />
                </ul>
              </div>
            </div>
          </div>
        <% @has_link? -> %>
          <Shared.nav_link
            item={@item}
            current={@current?}
            labels={@labels}
            class={[
              "flex items-center gap-2 rounded-lg px-2 py-1.5 min-h-9 text-sm",
              Shared.row_class(@active?)
            ]}
          >
            <.row_content item={@item} />
          </Shared.nav_link>
        <% true -> %>
          <span class="flex items-center gap-2 px-2 py-1.5 min-h-9 text-sm text-base-content/70">
            <.row_content item={@item} />
          </span>
      <% end %>
    </li>
    """
  end

  attr(:item, :map, required: true)

  defp row_content(assigns) do
    ~H"""
    <Icon.icon :if={@item.icon} name={@item.icon} class="size-5 shrink-0" />
    <span class="flex-1 min-w-0 truncate" title={@item.label}><%= @item.label %></span>
    <Shared.badge item={@item} />
    """
  end

  attr(:item, :map, required: true)
  attr(:open?, :boolean, required: true)
  attr(:children_id, :string, required: true)
  attr(:labels, :map, required: true)

  defp toggle_button(assigns) do
    ~H"""
    <button
      type="button"
      class="shrink-0 grid place-items-center size-9 rounded-lg hover:bg-base-300/60"
      aria-label={Labels.t(@labels, :toggle_children, @item.label)}
      aria-expanded={to_string(@open?)}
      x-bind:aria-expanded="String(open || filtering)"
      aria-controls={@children_id}
      x-on:click="open = !open"
    >
      <Icon.icon name="hero-chevron-down" class="size-4 nb2-chevron" />
    </button>
    """
  end
end
