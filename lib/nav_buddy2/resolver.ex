defmodule NavBuddy2.Resolver do
  @moduledoc """
  Filters the navigation tree based on user permissions.

  Walks the entire tree (sidebars → sections → items → children, at any depth)
  and removes every element the user is not permitted to see. Empty sections
  and sidebars are pruned, and so are group items (items without a `:to`) whose
  children were all removed.

  `NavBuddy2.Nav.nav/1` runs this once per render and hands the filtered tree
  to every renderer, so renderers never see elements the user cannot access.
  """

  alias NavBuddy2.Permissions

  @doc """
  Filters a list of sidebars, removing anything the user cannot see.
  """
  @spec filter(list(NavBuddy2.Sidebar.t()), any()) :: list(NavBuddy2.Sidebar.t())
  def filter(sidebars, user) when is_list(sidebars) do
    sidebars
    |> Enum.map(&filter_sidebar(&1, user))
    |> Enum.reject(&(&1.sections == []))
  end

  @doc """
  Filters a single sidebar's sections and items.

  If the user may not see the sidebar itself, the returned sidebar has no
  sections, so callers that render it directly cannot leak its contents.
  """
  @spec filter_sidebar(NavBuddy2.Sidebar.t(), any()) :: NavBuddy2.Sidebar.t()
  def filter_sidebar(sidebar, user) do
    if Permissions.can_render?(sidebar, user) do
      %{
        sidebar
        | sections:
            sidebar.sections
            |> Enum.filter(&Permissions.can_render?(&1, user))
            |> Enum.map(&%{&1 | items: filter_items(&1.items, user)})
            |> Enum.reject(&(&1.items == []))
      }
    else
      %{sidebar | sections: []}
    end
  end

  defp filter_items(items, user) do
    items
    |> Enum.filter(&Permissions.can_render?(&1, user))
    |> Enum.flat_map(fn item ->
      children = filter_items(item.children, user)

      # A pure group (no link of its own) that lost all of its children
      # would render as an empty heading, so drop it.
      if is_nil(item.to) and item.children != [] and children == [] do
        []
      else
        [%{item | children: children}]
      end
    end)
  end

  @doc """
  Flattens the entire navigation tree into a list of navigable entries.

  Every item with a `:to` path becomes an entry, at any depth. Each entry is a
  map with `:label`, `:to`, `:icon`, `:sidebar`, `:section`, `:parent`,
  `:breadcrumb`, `:target` and `:method`. Items inherit their parent's icon
  when they have none. Used by the command palette.
  """
  @spec flatten(list(NavBuddy2.Sidebar.t())) :: list(map())
  def flatten(sidebars) do
    for sidebar <- sidebars,
        section <- sidebar.sections,
        item <- section.items,
        entry <- flatten_item(item, sidebar, section, [], nil) do
      entry
    end
  end

  defp flatten_item(item, sidebar, section, ancestors, inherited_icon) do
    icon = item.icon || inherited_icon

    own =
      if item.to do
        trail = [sidebar.title, section.title | Enum.reverse(ancestors)] ++ [item.label]

        [
          %{
            label: item.label,
            to: item.to,
            icon: icon,
            sidebar: sidebar.title,
            section: section.title,
            parent: List.first(ancestors),
            breadcrumb: trail |> Enum.reject(&is_nil/1) |> Enum.join(" > "),
            target: item.target,
            method: item.method
          }
        ]
      else
        []
      end

    own ++
      Enum.flat_map(
        item.children,
        &flatten_item(&1, sidebar, section, [item.label | ancestors], icon)
      )
  end
end
