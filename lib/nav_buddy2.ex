defmodule NavBuddy2 do
  @moduledoc """
  Permission-aware, multi-layout navigation for Phoenix LiveView.

  Define the navigation once as `NavBuddy2.Sidebar`, `NavBuddy2.Section` and
  `NavBuddy2.Item` structs and render it with `NavBuddy2.Nav.nav/1`, which
  shows it as:

    - an icon rail with a collapsible detail panel (sidebar layout),
    - a top bar with dropdown menus (horizontal layout),
    - a slide-out drawer on small screens,
    - a Cmd/Ctrl+K command palette.

  ## Quick start

      defmodule MyAppWeb.Navigation do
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
                    %Item{label: "Dashboard", icon: "hero-squares-2x2", to: "/", exact: true},
                    %Item{
                      label: "Analytics",
                      icon: "hero-chart-bar",
                      permission: :view_analytics,
                      children: [
                        %Item{label: "Revenue", to: "/analytics/revenue"},
                        %Item{label: "Users", to: "/analytics/users"}
                      ]
                    }
                  ]
                }
              ]
            }
          ]
        end
      end

  Add `NavBuddy2.Hooks` to your `live_session` so `@current_path` stays up to
  date, then render the nav in your layout:

      <NavBuddy2.Nav.nav
        sidebars={MyAppWeb.Navigation.sidebars()}
        current_user={@current_user}
        current_path={@current_path}
      >
        <%= @inner_content %>
      </NavBuddy2.Nav.nav>

  Finally add `@import "nav_buddy2";` to `app.css`, and the Alpine plugin and
  `liveSocketDom()` to `app.js`. The README covers each step, permissions
  (`NavBuddy2.PermissionResolver`), icons (`NavBuddy2.Icon`) and translation
  (`NavBuddy2.Labels`).

  ## Design principles

    1. One navigation tree, many renderers.
    2. Permissions are resolved once, before rendering.
    3. UI state lives on the client; data state lives on the server.
    4. No ownership of host concerns (auth, icons, persistence).
  """

  alias NavBuddy2.{Sidebar, Section, Item}

  @doc """
  Convenience function to build a sidebar struct.
  """
  @spec sidebar(keyword()) :: Sidebar.t()
  def sidebar(attrs) when is_list(attrs) do
    struct!(Sidebar, attrs)
  end

  @doc """
  Convenience function to build a section struct.
  """
  @spec section(keyword()) :: Section.t()
  def section(attrs) when is_list(attrs) do
    struct!(Section, attrs)
  end

  @doc """
  Convenience function to build an item struct.
  """
  @spec item(keyword()) :: Item.t()
  def item(attrs) when is_list(attrs) do
    struct!(Item, attrs)
  end

  @doc """
  Builds a complete navigation tree from a keyword list DSL.

  ## Example

      NavBuddy2.build([
        dashboard: [
          title: "Dashboard",
          icon: "hero-home",
          sections: [
            [title: "Main", items: [
              [label: "Home", icon: "hero-home", to: "/"]
            ]]
          ]
        ]
      ])
  """
  @spec build(keyword()) :: [Sidebar.t()]
  def build(definition) when is_list(definition) do
    Enum.map(definition, fn {id, opts} ->
      sections =
        Keyword.get(opts, :sections, [])
        |> Enum.map(fn section_opts ->
          items =
            Keyword.get(section_opts, :items, [])
            |> Enum.map(&build_item/1)

          section(Keyword.put(section_opts, :items, items))
        end)

      sidebar(
        opts
        |> Keyword.put(:id, id)
        |> Keyword.put(:sections, sections)
      )
    end)
  end

  defp build_item(opts) when is_list(opts) do
    children =
      Keyword.get(opts, :children, [])
      |> Enum.map(&build_item/1)

    item(Keyword.put(opts, :children, children))
  end
end
