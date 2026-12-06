defmodule NavBuddy2.Renderer.CommandPalette do
  @moduledoc """
  Renders the Cmd/Ctrl+K command palette: a dialog listing every navigable
  page of every sidebar, at any depth, filtered as the user types.

  It expects `sidebars` that are already permission-filtered (done once by
  `NavBuddy2.Nav`). Items without a path and non-GET actions (such as a
  `:delete` link) are left out, because they cannot be opened from a list.

  Behaviour (filtering, arrow keys, Enter) lives in the `nb2Palette` Alpine
  component. Options are the links themselves, so navigation goes through the
  normal LiveView link handling.
  """
  use Phoenix.Component

  alias NavBuddy2.{Icon, Labels, Resolver}
  alias NavBuddy2.Renderer.Shared

  attr(:id, :string, required: true)
  attr(:sidebars, :list, required: true)
  attr(:labels, :map, default: NavBuddy2.Labels.defaults())
  attr(:class, :any, default: nil)

  def render(assigns) do
    palette_id = Shared.dom_id(assigns.id, ["palette"])

    entries =
      assigns.sidebars
      |> Resolver.flatten()
      |> Enum.reject(&(&1.method not in [nil, :get, "get"]))
      |> Enum.with_index()
      |> Enum.map(fn {entry, index} ->
        %{
          entry: entry,
          index: index,
          link: %{to: entry.to, method: entry.method, target: entry.target, children: []},
          option_id: "#{palette_id}-option-#{index}",
          search: String.downcase("#{entry.label} #{entry.breadcrumb}")
        }
      end)

    assigns =
      assigns
      |> assign(:palette_id, palette_id)
      |> assign(:listbox_id, "#{palette_id}-listbox")
      |> assign(:entries, entries)

    ~H"""
    <div
      id={@palette_id}
      x-data="nb2Palette"
      x-on:nav-buddy2:open-command-palette.window="show()"
      x-on:keydown.window="onShortcut($event)"
      class={@class}
    >
      <div
        x-show="open"
        x-cloak
        x-transition.opacity
        class="fixed inset-0 z-50 bg-black/60 flex items-start justify-center pt-[12vh] px-4"
        x-on:click.self="close()"
      >
        <div
          role="dialog"
          aria-modal="true"
          aria-label={Labels.t(@labels, :palette_title)}
          x-nb2-trap.noscroll="open"
          x-on:keydown.escape.prevent.stop="close()"
          class="w-full max-w-lg bg-base-100 rounded-2xl shadow-2xl border border-base-300 overflow-hidden"
        >
          <div class="flex items-center gap-3 px-4 py-3 border-b border-base-300">
            <Icon.icon name="hero-magnifying-glass" class="size-5 shrink-0 opacity-60" />
            <input
              type="text"
              data-nb2-autofocus
              role="combobox"
              aria-expanded="true"
              aria-controls={@listbox_id}
              aria-autocomplete="list"
              x-bind:aria-activedescendant="activeDescendant"
              x-model="query"
              placeholder={Labels.t(@labels, :palette_placeholder)}
              aria-label={Labels.t(@labels, :palette_placeholder)}
              autocomplete="off"
              spellcheck="false"
              x-on:keydown.arrow-down.prevent="move(1)"
              x-on:keydown.arrow-up.prevent="move(-1)"
              x-on:keydown.enter.prevent="select()"
              class="flex-1 min-w-0 bg-transparent border-0 outline-none focus:outline-none text-base placeholder:text-base-content/50"
            />
            <button
              type="button"
              class="kbd kbd-sm"
              x-on:click="close()"
              aria-label={Labels.t(@labels, :palette_close)}
            >
              Esc
            </button>
          </div>

          <ul
            id={@listbox_id}
            role="listbox"
            x-ref="list"
            aria-label={Labels.t(@labels, :palette_title)}
            class="max-h-80 overflow-y-auto p-2"
          >
            <li :for={e <- @entries} role="presentation" x-show={"isVisible(#{e.index})"}>
              <Shared.nav_link
                item={e.link}
                labels={@labels}
                id={e.option_id}
                role="option"
                tabindex="-1"
                data-nb2-option
                data-nb2-index={e.index}
                data-nb2-search={e.search}
                x-bind:aria-selected={"String(isSelected(#{e.index}))"}
                x-bind:class={"isSelected(#{e.index}) ? 'bg-primary text-primary-content' : 'hover:bg-base-200'"}
                x-on:mouseenter={"hover(#{e.index})"}
                x-on:click="close()"
                class="flex items-center gap-3 px-3 py-2.5 rounded-lg text-sm"
              >
                <Icon.icon name={e.entry.icon || "hero-arrow-right"} class="size-4 shrink-0 opacity-70" />
                <span class="font-medium truncate"><%= e.entry.label %></span>
                <span class="text-xs truncate opacity-70"><%= e.entry.breadcrumb %></span>
                <Icon.icon
                  :if={e.entry.target == "_blank"}
                  name="hero-arrow-top-right-on-square"
                  class="size-4 shrink-0 opacity-70 ml-auto"
                />
              </Shared.nav_link>
            </li>
          </ul>

          <p
            x-show="visible.length === 0"
            x-cloak
            role="status"
            class="px-4 py-8 text-center text-sm text-base-content/60"
          >
            <%= Labels.t(@labels, :no_results) %>
          </p>

          <div class="flex items-center gap-4 px-4 py-2 border-t border-base-300 text-xs text-base-content/60">
            <span class="flex items-center gap-1">
              <kbd class="kbd kbd-xs">↑↓</kbd> <%= Labels.t(@labels, :palette_navigate) %>
            </span>
            <span class="flex items-center gap-1">
              <kbd class="kbd kbd-xs">↵</kbd> <%= Labels.t(@labels, :palette_open) %>
            </span>
            <span class="flex items-center gap-1">
              <kbd class="kbd kbd-xs">Esc</kbd> <%= Labels.t(@labels, :palette_close) %>
            </span>
          </div>
        </div>
      </div>
    </div>
    """
  end
end
