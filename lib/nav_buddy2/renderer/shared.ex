defmodule NavBuddy2.Renderer.Shared do
  @moduledoc false
  # Building blocks shared by every renderer so links, badges, ids and
  # active styling behave the same in the rail, panel, top bar, drawer and
  # palette. Internal: the public API is NavBuddy2.Nav.nav/1.

  use Phoenix.Component

  alias NavBuddy2.{Active, Labels}

  # Alpine attributes renderers put on links (e.g. closing the drawer on click).
  @alpine_attrs ~w(x-on:click x-on:mouseenter x-on:focus x-on:keydown x-bind:class
                   x-bind:tabindex x-bind:aria-selected x-ref x-show tabindex role)

  @doc """
  Renders a navigation link for an item.

    * items with a `:method` (e.g. `:delete`) render `<.link href method>`;
    * items with a `:target` or an external URL render `<.link href target>`
      with `rel="noopener noreferrer"` for new tabs;
    * everything else renders `<.link navigate>` for LiveView navigation.

  `current` adds `aria-current="page"`. `labels` is needed only to announce
  links that open in a new tab.
  """
  attr(:item, :map, required: true)
  attr(:current, :boolean, default: false)
  attr(:labels, :map, default: nil)
  attr(:class, :any, default: nil)
  attr(:rest, :global, include: @alpine_attrs)
  slot(:inner_block, required: true)

  def nav_link(assigns) do
    assigns =
      assigns
      |> assign(:kind, link_kind(assigns.item))
      |> assign(:new_tab?, assigns.item.target == "_blank")
      |> assign(:aria_current, if(assigns.current, do: "page"))

    ~H"""
    <%= case @kind do %>
      <% :method -> %>
        <.link
          href={@item.to}
          method={@item.method}
          class={@class}
          aria-current={@aria_current}
          {@rest}
        ><%= render_slot(@inner_block) %></.link>
      <% :href -> %>
        <.link
          href={@item.to}
          target={@item.target}
          rel={if @new_tab?, do: "noopener noreferrer"}
          class={@class}
          aria-current={@aria_current}
          {@rest}
        ><%= render_slot(@inner_block) %><span :if={@new_tab? and @labels} class="sr-only"> (<%= Labels.t(@labels, :opens_in_new_tab) %>)</span></.link>
      <% :navigate -> %>
        <.link
          navigate={@item.to}
          class={@class}
          aria-current={@aria_current}
          {@rest}
        ><%= render_slot(@inner_block) %></.link>
    <% end %>
    """
  end

  @doc "Renders an item's badge, if any."
  attr(:item, :map, required: true)
  attr(:size, :string, default: "badge-sm")

  def badge(assigns) do
    ~H"""
    <span :if={@item.badge} class={["badge shrink-0", @size, @item.badge_class || "badge-ghost"]}>
      <%= @item.badge %>
    </span>
    """
  end

  @doc "How an item's link should be rendered: `:method`, `:href` or `:navigate`."
  @spec link_kind(map()) :: :method | :href | :navigate
  def link_kind(%{method: method}) when method not in [nil, :get, "get"], do: :method
  def link_kind(%{target: target}) when not is_nil(target), do: :href
  def link_kind(%{to: to}) when is_binary(to), do: if(external?(to), do: :href, else: :navigate)
  def link_kind(_), do: :navigate

  defp external?(to), do: String.match?(to, ~r{^([a-z][a-z0-9+.-]*:|//)}i)

  @doc """
  Builds a DOM id from a prefix and parts, keeping only characters that are
  safe in ids and CSS selectors.
  """
  @spec dom_id(String.t(), [term()]) :: String.t()
  def dom_id(prefix, parts) do
    [prefix | Enum.map(parts, &to_string/1)]
    |> Enum.map(&String.replace(&1, ~r/[^A-Za-z0-9_-]+/, "-"))
    |> Enum.join("-")
  end

  @doc """
  Lowercased text an item can be found by: its label plus every descendant's
  label. Renderers put it in `data-nb2-search` so Alpine filters never build
  JavaScript from labels.
  """
  @spec search_text(map()) :: String.t()
  def search_text(item) do
    [item.label | Enum.map(item.children, &search_text/1)]
    |> Enum.join(" ")
    |> String.downcase()
  end

  @doc "Search text for a whole section or sidebar."
  @spec search_text_for([map()]) :: String.t()
  def search_text_for(items), do: items |> Enum.map(&search_text/1) |> Enum.join(" ")

  @doc """
  Whether the item links to the current page itself (gets `aria-current`).
  A parent is never current on its children's pages; see `Active.current?/2`.
  """
  defdelegate current?(item, current_path), to: Active

  @doc "Whether the item or a descendant is active (highlighted row)."
  defdelegate active?(item, current_path), to: Active

  @doc """
  Whether an item's children start expanded: when `open_by_default` is set,
  when a child (at any depth) is active, or when the current page is below the
  item's own link. A group whose own link is the current page stays closed,
  unless a child links to that same page.
  """
  @spec open?(map(), String.t() | nil) :: boolean()
  def open?(item, current_path) do
    item.open_by_default == true or
      Enum.any?(item.children, &Active.active?(&1, current_path)) or
      (Active.self_active?(item, current_path) and not Active.current?(item, current_path))
  end

  @doc """
  Classes for a navigation row. Active rows get a tint, the primary text
  colour and a leading bar, so the state is not shown by colour alone.
  """
  @spec row_class(boolean()) :: list()
  def row_class(active?) do
    [
      "relative",
      if(active?,
        do:
          "bg-primary/10 text-primary font-medium before:absolute before:left-0 before:inset-y-1.5 before:w-0.5 before:rounded-full before:bg-primary",
        else: "text-base-content hover:bg-base-200"
      )
    ]
  end
end
