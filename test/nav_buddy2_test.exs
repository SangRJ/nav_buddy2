defmodule NavBuddy2Test do
  use ExUnit.Case

  alias NavBuddy2.{Sidebar, Section, Item}

  # ---------------------------------------------------------------------------
  # Struct tests
  # ---------------------------------------------------------------------------

  describe "NavBuddy2.Sidebar" do
    test "creates with defaults" do
      sidebar = %Sidebar{id: :home, title: "Home", icon: :home}
      assert sidebar.sections == []
      assert sidebar.position == :top
      assert sidebar.permission == nil
    end

    test "supports bottom position" do
      sidebar = %Sidebar{id: :settings, title: "Settings", icon: :cog, position: :bottom}
      assert sidebar.position == :bottom
    end
  end

  describe "NavBuddy2.Section" do
    test "creates with defaults" do
      section = %Section{title: "Main"}
      assert section.items == []
      assert section.permission == nil
    end
  end

  describe "NavBuddy2.Item" do
    test "creates with defaults" do
      item = %Item{label: "Home"}
      assert item.children == []
      assert item.exact == false
      assert item.open_by_default == false
      assert item.badge == nil
      assert item.permission == nil
    end

    test "supports all fields" do
      item = %Item{
        id: :home,
        label: "Home",
        icon: :home,
        to: "/",
        permission: :view_home,
        badge: "3",
        badge_class: "badge-primary",
        exact: true,
        target: "_blank",
        children: [%Item{label: "Child", to: "/child"}]
      }

      assert item.badge == "3"
      assert item.exact == true
      assert length(item.children) == 1
    end
  end

  # ---------------------------------------------------------------------------
  # Builder DSL tests
  # ---------------------------------------------------------------------------

  describe "NavBuddy2.build/1" do
    test "builds navigation from keyword list" do
      result =
        NavBuddy2.build(
          home: [
            title: "Home",
            icon: :home,
            sections: [
              [
                title: "Main",
                items: [
                  [label: "Dashboard", icon: :squares, to: "/"]
                ]
              ]
            ]
          ]
        )

      assert length(result) == 1
      sidebar = hd(result)
      assert sidebar.id == :home
      assert sidebar.title == "Home"
      assert length(sidebar.sections) == 1
      assert hd(sidebar.sections).title == "Main"
      assert length(hd(sidebar.sections).items) == 1
    end

    test "builds nested children" do
      result =
        NavBuddy2.build(
          tasks: [
            title: "Tasks",
            icon: :check,
            sections: [
              [
                title: "Work",
                items: [
                  [
                    label: "Projects",
                    icon: :folder,
                    children: [
                      [label: "Project A", to: "/projects/a"],
                      [label: "Project B", to: "/projects/b"]
                    ]
                  ]
                ]
              ]
            ]
          ]
        )

      item = hd(hd(hd(result).sections).items)
      assert item.label == "Projects"
      assert length(item.children) == 2
      assert hd(item.children).label == "Project A"
    end

    test "builds children at any depth, with string icons" do
      [sidebar] =
        NavBuddy2.build(
          home: [
            title: "Home",
            icon: "hero-home",
            sections: [
              [
                items: [
                  [
                    label: "Projects",
                    icon: "hero-folder",
                    children: [
                      [label: "Archived", to: "/a", children: [[label: "2025", to: "/a/2025"]]]
                    ]
                  ]
                ]
              ]
            ]
          ]
        )

      [%Item{children: [%Item{children: [grandchild]}]} = projects] = hd(sidebar.sections).items
      assert projects.icon == "hero-folder"
      assert %Item{label: "2025", to: "/a/2025", children: []} = grandchild
    end
  end

  # ---------------------------------------------------------------------------
  # Convenience function tests
  # ---------------------------------------------------------------------------

  describe "convenience functions" do
    test "sidebar/1" do
      s = NavBuddy2.sidebar(id: :test, title: "Test", icon: :home)
      assert %Sidebar{} = s
      assert s.id == :test
    end

    test "section/1" do
      s = NavBuddy2.section(title: "Test")
      assert %Section{} = s
      assert s.title == "Test"
    end

    test "item/1" do
      i = NavBuddy2.item(label: "Test", to: "/test")
      assert %Item{} = i
      assert i.label == "Test"
    end
  end
end
