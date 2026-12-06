defmodule NavBuddy2.ResolverTest do
  # Changes application env, so it cannot run concurrently with other tests.
  use ExUnit.Case, async: false

  alias NavBuddy2.{Item, Section, Sidebar}

  defmodule ListResolver do
    @behaviour NavBuddy2.PermissionResolver

    @impl true
    def can?(%{permissions: permissions}, permission), do: permission in permissions
  end

  setup do
    previous = Application.get_env(:nav_buddy2, :permission_resolver)
    Application.put_env(:nav_buddy2, :permission_resolver, __MODULE__.ListResolver)

    on_exit(fn ->
      if previous,
        do: Application.put_env(:nav_buddy2, :permission_resolver, previous),
        else: Application.delete_env(:nav_buddy2, :permission_resolver)
    end)
  end

  defp user(permissions), do: %{permissions: permissions}

  defp tree do
    [
      %Sidebar{
        id: :home,
        title: "Home",
        icon: "hero-home",
        sections: [
          %Section{
            title: "Overview",
            items: [
              %Item{label: "Dashboard", to: "/", icon: "hero-squares-2x2"},
              %Item{
                label: "Projects",
                icon: "hero-folder",
                children: [
                  %Item{label: "Secret", to: "/projects/secret", permission: :secret},
                  %Item{
                    label: "Archived",
                    to: "/projects/archived",
                    children: [
                      %Item{label: "2025", to: "/projects/archived/2025", permission: :history}
                    ]
                  }
                ]
              }
            ]
          },
          %Section{
            title: "Editing",
            permission: :edit,
            items: [%Item{label: "Editor", to: "/editor"}]
          }
        ]
      },
      %Sidebar{
        id: :settings,
        title: "Settings",
        icon: "hero-cog-6-tooth",
        permission: :admin,
        sections: [%Section{title: "Account", items: [%Item{label: "Profile", to: "/settings"}]}]
      }
    ]
  end

  defp labels(sidebars) do
    sidebars
    |> NavBuddy2.Resolver.flatten()
    |> Enum.map(& &1.label)
  end

  describe "filter/2" do
    test "keeps everything the user may see" do
      all = user([:secret, :history, :edit, :admin])
      assert labels(NavBuddy2.Resolver.filter(tree(), all)) == labels(tree())
    end

    test "removes sidebars, sections, items and children at any depth" do
      result = NavBuddy2.Resolver.filter(tree(), user([]))

      assert Enum.map(result, & &1.id) == [:home]
      assert Enum.map(hd(result).sections, & &1.title) == ["Overview"]
      assert labels(result) == ["Dashboard", "Archived"]
    end

    test "a nil user sees only ungated elements" do
      assert labels(NavBuddy2.Resolver.filter(tree(), nil)) == ["Dashboard", "Archived"]
    end

    test "drops a group without a link once all its children are gone" do
      sidebars = [
        %Sidebar{
          id: :s,
          title: "S",
          sections: [
            %Section{
              items: [
                %Item{
                  label: "Group",
                  children: [%Item{label: "Gated", to: "/g", permission: :x}]
                },
                %Item{label: "Kept", to: "/kept"}
              ]
            }
          ]
        }
      ]

      [%{sections: [%{items: items}]}] = NavBuddy2.Resolver.filter(sidebars, user([]))
      assert Enum.map(items, & &1.label) == ["Kept"]
    end

    test "keeps an item with a link even when its children are all gone" do
      sidebars = [
        %Sidebar{
          id: :s,
          title: "S",
          sections: [
            %Section{
              items: [
                %Item{
                  label: "Parent",
                  to: "/p",
                  children: [%Item{label: "Gated", to: "/p/g", permission: :x}]
                }
              ]
            }
          ]
        }
      ]

      [%{sections: [%{items: [parent]}]}] = NavBuddy2.Resolver.filter(sidebars, user([]))
      assert parent.label == "Parent"
      assert parent.children == []
    end

    test "removes sidebars left without sections" do
      assert NavBuddy2.Resolver.filter(
               [%Sidebar{id: :empty, title: "Empty", sections: []}],
               user([])
             ) == []
    end
  end

  describe "filter_sidebar/2" do
    test "returns the sidebar's visible structure" do
      result = NavBuddy2.Resolver.filter_sidebar(hd(tree()), user([:edit]))
      assert result.id == :home
      assert Enum.map(result.sections, & &1.title) == ["Overview", "Editing"]
    end

    test "returns no sections when the sidebar itself is denied, so nothing leaks" do
      settings = List.last(tree())
      assert NavBuddy2.Resolver.filter_sidebar(settings, user([])).sections == []
      assert NavBuddy2.Resolver.filter_sidebar(settings, user([:admin])).sections != []
    end
  end

  describe "flatten/1" do
    test "includes every linked item at any depth, in tree order" do
      assert labels(tree()) == ["Dashboard", "Secret", "Archived", "2025", "Editor", "Profile"]
    end

    test "skips items without a path but keeps their children" do
      entries = NavBuddy2.Resolver.flatten(tree())
      refute Enum.any?(entries, &(&1.label == "Projects"))
    end

    test "builds a breadcrumb from the sidebar, the section and the ancestors" do
      entry = Enum.find(NavBuddy2.Resolver.flatten(tree()), &(&1.label == "2025"))

      assert entry.breadcrumb == "Home > Overview > Projects > Archived > 2025"
      assert entry.sidebar == "Home"
      assert entry.section == "Overview"
      assert entry.parent == "Archived"
      assert entry.to == "/projects/archived/2025"
    end

    test "leaves out a missing section title" do
      sidebars = [
        %Sidebar{id: :s, title: "S", sections: [%Section{items: [%Item{label: "A", to: "/a"}]}]}
      ]

      assert [%{breadcrumb: "S > A", parent: nil}] = NavBuddy2.Resolver.flatten(sidebars)
    end

    test "inherits the nearest ancestor's icon" do
      entries = NavBuddy2.Resolver.flatten(tree())
      assert Enum.find(entries, &(&1.label == "2025")).icon == "hero-folder"
      assert Enum.find(entries, &(&1.label == "Dashboard")).icon == "hero-squares-2x2"
    end

    test "carries target and method" do
      sidebars = [
        %Sidebar{
          id: :s,
          title: "S",
          sections: [
            %Section{
              items: [
                %Item{label: "Docs", to: "https://example.com", target: "_blank"},
                %Item{label: "Sign out", to: "/sign-out", method: :delete}
              ]
            }
          ]
        }
      ]

      assert [%{target: "_blank", method: nil}, %{target: nil, method: :delete}] =
               NavBuddy2.Resolver.flatten(sidebars)
    end
  end
end
