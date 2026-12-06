defmodule NavBuddy2.ActiveTest do
  use ExUnit.Case, async: true

  alias NavBuddy2.{Active, Item, Section, Sidebar}

  defp item(attrs), do: struct!(Item, Keyword.merge([label: "Item"], attrs))

  defp sidebar(id, sections),
    do: %Sidebar{id: id, title: "#{id}", icon: "hero-home", sections: sections}

  describe "active?/2" do
    test "exact match" do
      item = item(to: "/dashboard", exact: true)
      assert Active.active?(item, "/dashboard")
      refute Active.active?(item, "/dashboard/sub")
    end

    test "prefix match by default" do
      item = item(to: "/projects")
      assert Active.active?(item, "/projects")
      assert Active.active?(item, "/projects/123")
      refute Active.active?(item, "/projectsxyz")
    end

    test "an item without a path is not active by itself" do
      refute Active.active?(item(to: nil), "/anything")
    end

    test "a parent is active when a child matches" do
      parent = item(to: nil, children: [item(to: "/tasks/kitchen")])
      assert Active.active?(parent, "/tasks/kitchen")
      refute Active.active?(parent, "/other")
    end

    test "a parent is active when a grandchild matches" do
      grandchild = item(to: "/a/b/c")
      parent = item(to: nil, children: [item(to: nil, children: [grandchild])])
      assert Active.active?(parent, "/a/b/c")
    end

    test "trailing slashes are normalized" do
      item = item(to: "/test/")
      assert Active.active?(item, "/test")
      assert Active.active?(item, "/test/")
    end

    test "query strings and fragments are ignored" do
      item = item(to: "/reports", exact: true)
      assert Active.active?(item, "/reports?page=2")
      assert Active.active?(item, "/reports#top")
    end

    test "a non-exact root link is active only on the root (regression)" do
      root = item(to: "/")
      assert Active.active?(root, "/")
      refute Active.active?(root, "/projects")
    end

    test "a nil or empty current path never matches" do
      refute Active.active?(item(to: "/"), nil)
      refute Active.active?(item(to: "/"), "")
    end
  end

  describe "current?/2" do
    test "is true only for the page itself, not for the pages below it (regression)" do
      parent = item(to: "/projects/archived", children: [item(to: "/projects/archived/2025")])

      assert Active.current?(parent, "/projects/archived")
      refute Active.current?(parent, "/projects/archived/2025")
      refute Active.current?(item(to: "/settings"), "/settings/profile")

      # still active, so its row is highlighted and its group opens
      assert Active.active?(parent, "/projects/archived/2025")
      assert Active.self_active?(parent, "/projects/archived/2025")
    end

    test "ignores trailing slashes, query strings and fragments" do
      assert Active.current?(item(to: "/reports/"), "/reports")
      assert Active.current?(item(to: "/reports"), "/reports/?page=2#top")
      assert Active.current?(item(to: "/reports?tab=traffic"), "/reports")
    end

    test "matches the root only on the root" do
      assert Active.current?(item(to: "/"), "/")
      refute Active.current?(item(to: "/"), "/projects")
    end

    test "is false without a path or a link" do
      refute Active.current?(item(to: nil), "/")
      refute Active.current?(item(to: "/"), nil)
      refute Active.current?(item(to: "/"), "")
      refute Active.current?(item(to: "https://example.com/"), "/")
    end

    test "agrees with exact items" do
      exact = item(to: "/dashboard", exact: true)
      assert Active.current?(exact, "/dashboard")
      refute Active.current?(exact, "/dashboard/sub")
    end
  end

  describe "action links and empty targets" do
    test "a non-GET method link is never active or current, even on its own path" do
      sign_out = item(to: "/sign-out", method: :delete)
      refute Active.active?(sign_out, "/sign-out")
      refute Active.current?(sign_out, "/sign-out")

      assert Active.current?(item(to: "/sign-out", method: :get), "/sign-out")
      assert Active.current?(item(to: "/sign-out", method: "get"), "/sign-out")
    end

    test "a method link is never picked as the active page or a breadcrumb" do
      sidebars = [
        sidebar(:account, [
          %Section{items: [item(label: "Sign out", to: "/account", method: :delete)]}
        ])
      ]

      assert Active.find_active(sidebars, "/account") == nil
      assert Active.breadcrumbs(sidebars, "/account") == []
    end

    test "links with an empty target are never active" do
      for to <- ["#", "", "?tab=1", "#top"] do
        refute Active.active?(item(to: to), "/anything"), "#{inspect(to)} matched"
        refute Active.current?(item(to: to), "/"), "#{inspect(to)} was current"
      end
    end
  end

  describe "self_active?/2" do
    test "ignores children" do
      parent = item(to: "/parent", children: [item(to: "/other/child")])
      assert Active.active?(parent, "/other/child")
      refute Active.self_active?(parent, "/other/child")
    end
  end

  describe "sidebar_active?/2" do
    test "checks every section" do
      sidebar =
        sidebar(:test, [
          %Section{title: "A", items: [item(to: "/page-a")]},
          %Section{title: "B", items: [item(to: "/page-b")]}
        ])

      assert Active.sidebar_active?(sidebar, "/page-a")
      assert Active.sidebar_active?(sidebar, "/page-b")
      refute Active.sidebar_active?(sidebar, "/page-c")
    end
  end

  describe "find_active/2" do
    setup do
      settings =
        sidebar(:settings, [
          %Section{
            title: "Account",
            items: [
              item(label: "Settings", to: "/settings"),
              item(label: "Profile", to: "/settings/profile")
            ]
          }
        ])

      projects =
        sidebar(:projects, [
          %Section{
            items: [
              item(
                label: "Projects",
                to: nil,
                children: [
                  item(
                    label: "Archived",
                    to: "/projects/archived",
                    children: [item(label: "2025", to: "/projects/archived/2025")]
                  )
                ]
              )
            ]
          }
        ])

      %{sidebars: [settings, projects]}
    end

    test "returns the most specific match", %{sidebars: sidebars} do
      assert {%Sidebar{id: :settings}, trail} = Active.find_active(sidebars, "/settings/profile")
      assert Enum.map(trail, & &1.label) == ["Profile"]
    end

    test "returns the full trail for nested items", %{sidebars: sidebars} do
      assert {%Sidebar{id: :projects}, trail} =
               Active.find_active(sidebars, "/projects/archived/2025")

      assert Enum.map(trail, & &1.label) == ["Projects", "Archived", "2025"]
    end

    test "on a tie, the first match in tree order wins" do
      first = sidebar(:first, [%Section{items: [item(label: "One", to: "/same")]}])
      second = sidebar(:second, [%Section{items: [item(label: "Two", to: "/same")]}])

      assert {%Sidebar{id: :first}, [%Item{label: "One"}]} =
               Active.find_active([first, second], "/same")
    end

    test "returns nil without a match", %{sidebars: sidebars} do
      assert Active.find_active(sidebars, "/nowhere") == nil
      assert Active.find_active(sidebars, nil) == nil
      assert Active.find_active([], "/settings") == nil
    end

    test "find_active_item/2 keeps the old {sidebar_title, label} shape", %{sidebars: sidebars} do
      assert Active.find_active_item(sidebars, "/settings/profile") == {"settings", "Profile"}
      assert Active.find_active_item(sidebars, "/nowhere") == nil
    end

    test "breadcrumbs/2 lists the sidebar, the ancestors and the page", %{sidebars: sidebars} do
      assert Active.breadcrumbs(sidebars, "/projects/archived/2025") == [
               %{label: "projects", to: nil, current: false},
               %{label: "Projects", to: nil, current: false},
               %{label: "Archived", to: "/projects/archived", current: false},
               %{label: "2025", to: "/projects/archived/2025", current: true}
             ]

      assert Active.breadcrumbs(sidebars, "/nowhere") == []
    end

    test "breadcrumbs/2 does not mark a crumb current on a page below it", %{sidebars: sidebars} do
      assert Active.breadcrumbs(sidebars, "/projects/archived/2025/q3") == [
               %{label: "projects", to: nil, current: false},
               %{label: "Projects", to: nil, current: false},
               %{label: "Archived", to: "/projects/archived", current: false},
               %{label: "2025", to: "/projects/archived/2025", current: false}
             ]
    end
  end

  describe "simple_link_path/1" do
    test "returns the path of a sidebar with a single childless link" do
      assert Active.simple_link_path(sidebar(:help, [%Section{items: [item(to: "/help")]}])) ==
               "/help"
    end

    test "returns nil for anything else" do
      assert Active.simple_link_path(sidebar(:a, [%Section{items: [item(to: nil)]}])) == nil

      assert Active.simple_link_path(
               sidebar(:b, [%Section{items: [item(to: "/a"), item(to: "/b")]}])
             ) ==
               nil

      assert Active.simple_link_path(
               sidebar(:c, [%Section{items: [item(to: "/a", children: [item(to: "/a/b")])]}])
             ) == nil

      assert Active.simple_link_path(
               sidebar(:d, [%Section{items: [item(to: "/a")]}, %Section{items: [item(to: "/b")]}])
             ) == nil
    end
  end
end
