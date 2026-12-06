defmodule NavBuddy2.Active do
  @moduledoc """
  Determines whether navigation items are "active" for the current path.

  Items match by prefix by default (`/projects` is active on `/projects/42`),
  or exactly when `exact: true`. A parent is active when any descendant is
  active, at any depth.

  When several items match (for example `/settings` and `/settings/profile`),
  `find_active/2` picks the most specific one: the match with the longest path.

  Being active is not the same as being the current page: on
  `/settings/profile`, a `/settings` link is active (its row is highlighted and
  its group opens) but only the `/settings/profile` link is `current?/2`, so
  only that link gets `aria-current="page"`.
  """

  @doc """
  Returns `true` if the item itself or any of its descendants matches the path.
  """
  @spec active?(NavBuddy2.Item.t(), String.t() | nil) :: boolean()
  def active?(item, current_path) do
    self_active?(item, current_path) or Enum.any?(item.children, &active?(&1, current_path))
  end

  @doc """
  Returns `true` if the item's own `:to` matches the path (children are ignored):
  exactly for `exact: true` items, otherwise the path itself or a page below it.

  Action links (a non-GET `:method`, such as a `:delete` sign-out link) are
  never active: they are not pages. Neither are links with an empty target
  such as `"#"`.
  """
  @spec self_active?(NavBuddy2.Item.t(), String.t() | nil) :: boolean()
  def self_active?(%{to: nil}, _current_path), do: false

  def self_active?(%{method: method}, _current_path) when method not in [nil, :get, "get"],
    do: false

  def self_active?(%{to: to} = item, current_path) do
    path = normalize(current_path)
    target = normalize(to)

    cond do
      path == "" or target == "" -> false
      Map.get(item, :exact, false) -> path == target
      true -> path == target or String.starts_with?(path, prefix(target))
    end
  end

  @doc """
  Returns `true` if the item links to the current page itself: its `:to` equals
  the path, ignoring trailing slashes, the query string and the fragment.

  Unlike `active?/2` and `self_active?/2`, a link is never current on the pages
  below it, so at most one page's links get `aria-current="page"`.
  """
  @spec current?(NavBuddy2.Item.t(), String.t() | nil) :: boolean()
  def current?(item, current_path) do
    self_active?(item, current_path) and normalize(item.to) == normalize(current_path)
  end

  @doc """
  Returns `true` if any item in the sidebar's sections matches the current path.
  """
  @spec sidebar_active?(NavBuddy2.Sidebar.t(), String.t() | nil) :: boolean()
  def sidebar_active?(%{sections: sections}, current_path) do
    Enum.any?(sections, fn section -> Enum.any?(section.items, &active?(&1, current_path)) end)
  end

  @doc """
  Finds the most specific item matching the path across all sidebars.

  Returns `{sidebar, trail}` where `trail` is the list of items from the
  top-level item down to the matched item, or `nil` when nothing matches.
  """
  @spec find_active(list(NavBuddy2.Sidebar.t()), String.t() | nil) ::
          {NavBuddy2.Sidebar.t(), [NavBuddy2.Item.t()]} | nil
  def find_active(sidebars, current_path) when is_list(sidebars) do
    candidates =
      for sidebar <- sidebars,
          section <- sidebar.sections,
          item <- section.items,
          trail <- matching_trails(item, current_path, []) do
        {sidebar, trail}
      end

    # Longest matching path wins; on a tie, the first one in tree order.
    candidates
    |> Enum.with_index()
    |> Enum.max_by(
      fn {{_sidebar, trail}, index} ->
        {String.length(normalize(List.last(trail).to)), -index}
      end,
      fn -> nil end
    )
    |> case do
      nil -> nil
      {match, _index} -> match
    end
  end

  defp matching_trails(item, current_path, ancestors) do
    trail = ancestors ++ [item]
    own = if self_active?(item, current_path), do: [trail], else: []
    own ++ Enum.flat_map(item.children, &matching_trails(&1, current_path, trail))
  end

  @doc """
  Finds the currently active item and returns `{sidebar_title, item_label}`,
  or `nil` if nothing matches. Kept for backwards compatibility; prefer
  `find_active/2` or `breadcrumbs/2`.
  """
  @spec find_active_item(list(NavBuddy2.Sidebar.t()), String.t() | nil) ::
          {String.t(), String.t()} | nil
  def find_active_item(sidebars, current_path) when is_list(sidebars) do
    case find_active(sidebars, current_path) do
      {sidebar, trail} -> {sidebar.title, List.last(trail).label}
      nil -> nil
    end
  end

  @doc """
  Returns the breadcrumb trail for the current path as a list of
  `%{label: String.t(), to: String.t() | nil, current: boolean()}` maps: the
  sidebar title first, then each ancestor item, then the most specific match.
  Returns `[]` when nothing matches.

  The last crumb is `current: true` only when it is the current page itself.
  On a page below it that is not in the navigation (for example
  `/projects/42` under a `/projects` link) it is `current: false`, so it can be
  rendered as a link up instead of claiming to be the current page.
  """
  @spec breadcrumbs(list(NavBuddy2.Sidebar.t()), String.t() | nil) :: [
          %{label: String.t(), to: String.t() | nil, current: boolean()}
        ]
  def breadcrumbs(sidebars, current_path) do
    case find_active(sidebars, current_path) do
      {sidebar, trail} ->
        crumbs =
          Enum.map(trail, &%{label: &1.label, to: &1.to, current: current?(&1, current_path)})

        [%{label: sidebar.title, to: nil, current: false} | crumbs]

      nil ->
        []
    end
  end

  @doc """
  Returns the item's `to` path when a sidebar is a "simple link", i.e. it has
  exactly one section with one item that has a `to` path and no children.
  Returns `nil` otherwise.
  """
  @spec simple_link_path(NavBuddy2.Sidebar.t()) :: String.t() | nil
  def simple_link_path(%{sections: [%{items: [%{to: to, children: []}]}]}) when not is_nil(to),
    do: to

  def simple_link_path(_), do: nil

  # Strip trailing slashes and any query string or fragment for consistent matching.
  defp normalize(nil), do: ""

  defp normalize(path) when is_binary(path) do
    path = path |> String.split(["?", "#"], parts: 2) |> hd()

    case String.trim_trailing(path, "/") do
      "" -> if path == "", do: "", else: "/"
      trimmed -> trimmed
    end
  end

  defp normalize(_), do: ""

  # "/" becomes "//", which no real path starts with, so a root link only
  # matches "/" itself instead of every page.
  defp prefix(path), do: path <> "/"
end
