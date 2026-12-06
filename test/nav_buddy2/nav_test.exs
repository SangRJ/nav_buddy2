defmodule NavBuddy2.NavTest do
  # Some tests change application env (the permission resolver).
  use ExUnit.Case, async: false

  import Phoenix.Component, only: [sigil_H: 2]
  import Phoenix.LiveViewTest

  alias NavBuddy2.{Item, Section, Sidebar}

  @tricky ~s(Bob's "quoted" \\ </script><b>x</b>)

  defmodule AdminResolver do
    @behaviour NavBuddy2.PermissionResolver

    @impl true
    def can?(%{admin: admin?}, :admin), do: admin?
    def can?(_user, _permission), do: true
  end

  setup do
    previous = Application.get_env(:nav_buddy2, :permission_resolver)
    Application.delete_env(:nav_buddy2, :permission_resolver)

    on_exit(fn ->
      if previous,
        do: Application.put_env(:nav_buddy2, :permission_resolver, previous),
        else: Application.delete_env(:nav_buddy2, :permission_resolver)
    end)
  end

  defp sidebars do
    [
      %Sidebar{
        id: :home,
        title: "Home",
        icon: "hero-home",
        sections: [
          %Section{
            title: "Overview",
            items: [
              %Item{label: "Dashboard", to: "/", exact: true, icon: "hero-squares-2x2"},
              %Item{
                label: "Projects",
                icon: "hero-folder",
                children: [
                  %Item{
                    label: "Archived",
                    to: "/projects/archived",
                    children: [%Item{label: "2025", to: "/projects/archived/2025"}]
                  }
                ]
              }
            ]
          }
        ]
      },
      %Sidebar{
        id: "my settings!",
        title: "Settings",
        icon: "hero-cog-6-tooth",
        position: :bottom,
        permission: :admin,
        sections: [
          %Section{
            title: "Account",
            items: [
              %Item{label: "Profile", to: "/settings/profile"},
              %Item{label: "Secret admin page", to: "/settings/secret"}
            ]
          }
        ]
      }
    ]
  end

  defp tricky_sidebars do
    [
      %Sidebar{
        id: :tricky,
        title: @tricky,
        icon: "hero-home",
        sections: [
          %Section{
            title: @tricky,
            items: [
              %Item{
                label: @tricky,
                to: "/tricky",
                badge: @tricky,
                children: [%Item{label: @tricky, to: "/tricky/child"}]
              },
              %Item{label: @tricky, to: "https://example.com", target: "_blank"}
            ]
          }
        ]
      },
      %Sidebar{
        id: :other,
        title: "Other",
        icon: "hero-folder",
        sections: [%Section{items: [%Item{label: @tricky, to: "/other"}]}]
      }
    ]
  end

  # Renders the nav with the given attributes and a page body.
  defp render_nav(attrs) do
    assigns = %{attrs: Map.merge(%{sidebars: sidebars(), current_path: "/"}, Map.new(attrs))}

    rendered_to_string(~H"""
    <NavBuddy2.Nav.nav {@attrs}>
      <p id="page-content">Page body</p>
    </NavBuddy2.Nav.nav>
    """)
  end

  defp query(html, selector), do: html |> LazyHTML.from_fragment() |> LazyHTML.query(selector)
  defp count(html, selector), do: html |> query(selector) |> Enum.count()
  defp attr(html, selector, name), do: html |> query(selector) |> LazyHTML.attribute(name)

  test "renders the page content exactly once, inside <main>" do
    html = render_nav(%{})

    assert count(html, "#page-content") == 1
    assert count(html, "main #page-content") == 1
    assert count(html, "main") == 1
  end

  test "the skip link points at <main>" do
    html = render_nav(%{id: "app-nav"})

    assert attr(html, "main", "id") == ["app-nav-main"]
    assert attr(html, "a[href='#app-nav-main']", "href") == ["#app-nav-main"]
    assert html =~ "Skip to content"
  end

  test "every id in the whole nav is unique" do
    for path <- ["/", "/projects/archived/2025", "/settings/profile", nil] do
      ids = render_nav(%{current_path: path}) |> query("[id]") |> LazyHTML.attribute("id")

      assert ids == Enum.uniq(ids),
             "duplicate ids at #{inspect(path)}: #{inspect(ids -- Enum.uniq(ids))}"
    end
  end

  test "every aria-controls points at an element that exists" do
    html = render_nav(%{current_path: "/projects/archived/2025"})
    ids = html |> query("[id]") |> LazyHTML.attribute("id") |> MapSet.new()

    for target <- attr(html, "[aria-controls]", "aria-controls") do
      assert target in ids, "aria-controls=#{inspect(target)} has no matching id"
    end
  end

  test "labels never end up inside Alpine expressions, and the markup stays well-formed" do
    html = render_nav(%{sidebars: tricky_sidebars(), current_path: "/tricky/child"})

    alpine_values =
      Regex.scan(~r/\s(?:x-[\w:.-]+|@[\w:.-]+)="([^"]*)"/, html, capture: :all_but_first)

    for [value] <- alpine_values do
      refute value =~ "Bob", "label leaked into an Alpine attribute: #{value}"
    end

    # The only closing script tag is the nav's own preference script.
    assert length(String.split(html, "</script>")) == 2
    refute html =~ "<b>x</b>"
    assert count(html, "#page-content") == 1
  end

  describe "layout and collapsed state" do
    test "defaults to the sidebar layout, expanded" do
      html = render_nav(%{})
      assert attr(html, "[data-nb2-root]", "data-nb2-layout") == ["sidebar"]
      assert attr(html, "[data-nb2-root]", "data-nb2-collapsed") == ["false"]
    end

    test "accepts horizontal, and auto falls back to sidebar" do
      assert attr(render_nav(%{layout: "horizontal"}), "[data-nb2-root]", "data-nb2-layout") == [
               "horizontal"
             ]

      assert attr(render_nav(%{layout: "auto"}), "[data-nb2-root]", "data-nb2-layout") == [
               "sidebar"
             ]
    end

    test "collapsed sets the default collapsed state" do
      assert attr(render_nav(%{collapsed: true}), "[data-nb2-root]", "data-nb2-collapsed") == [
               "true"
             ]
    end

    test "the preference script applies stored choices before paint and carries the nonce" do
      html = render_nav(%{csp_nonce: "abc123"})

      assert attr(html, "[data-nb2-root] > script", "nonce") == ["abc123"]
      assert html =~ "nav_buddy2_preferences"
      assert html =~ "document.currentScript.parentNode"
    end
  end

  describe "active sidebar" do
    test "defaults to the sidebar that contains the current page" do
      html = render_nav(%{current_path: "/settings/profile"})

      assert attr(html, "[data-nb2-root]", "data-nb2-active-sidebar") == ["my settings!"]
      assert attr(html, "[data-nb2-root]", "data-nb2-default-sidebar") == ["my settings!"]
    end

    test "falls back to the first sidebar when no page matches" do
      html = render_nav(%{current_path: "/nowhere"})

      assert attr(html, "[data-nb2-root]", "data-nb2-active-sidebar") == [""]
      assert attr(html, "[data-nb2-root]", "data-nb2-default-sidebar") == ["home"]
    end

    test "a requested sidebar id wins, as an atom or a string" do
      assert attr(
               render_nav(%{active_sidebar_id: "my settings!"}),
               "[data-nb2-root]",
               "data-nb2-default-sidebar"
             ) ==
               ["my settings!"]

      assert attr(
               render_nav(%{active_sidebar_id: :home, current_path: "/settings/profile"}),
               "[data-nb2-root]",
               "data-nb2-default-sidebar"
             ) ==
               ["home"]
    end

    test "an unknown requested id is ignored" do
      html = render_nav(%{active_sidebar_id: :does_not_exist, current_path: "/settings/profile"})
      assert attr(html, "[data-nb2-root]", "data-nb2-default-sidebar") == ["my settings!"]
    end
  end

  describe "icon rail" do
    test "shows with two or more sidebars by default" do
      assert count(render_nav(%{}), "[data-nb2-rail]") == 1
    end

    test "hides with a single sidebar by default" do
      assert count(render_nav(%{sidebars: [hd(sidebars())]}), "[data-nb2-rail]") == 0
    end

    test "can be forced on or off" do
      assert count(render_nav(%{sidebars: [hd(sidebars())], rail: true}), "[data-nb2-rail]") == 1
      assert count(render_nav(%{rail: false}), "[data-nb2-rail]") == 0
    end
  end

  describe "permissions" do
    test "with no resolver configured, everything renders" do
      assert render_nav(%{}) =~ "Secret admin page"
    end

    test "hidden sidebars do not leak into any renderer" do
      Application.put_env(:nav_buddy2, :permission_resolver, AdminResolver)

      html = render_nav(%{current_user: %{admin: false}})
      refute html =~ "Secret admin page"
      refute html =~ "my settings!"
      assert html =~ "Dashboard"

      assert render_nav(%{current_user: %{admin: true}}) =~ "Secret admin page"
    end

    test "a nil user sees only ungated elements when a resolver is configured" do
      Application.put_env(:nav_buddy2, :permission_resolver, AdminResolver)

      html = render_nav(%{current_user: nil})
      refute html =~ "Secret admin page"
      assert html =~ "Dashboard"
    end
  end

  describe "labels" do
    test "overrides replace the default text" do
      html = render_nav(%{labels: %{skip_to_content: "Zum Inhalt springen"}})
      assert html =~ "Zum Inhalt springen"
      refute html =~ "Skip to content"
    end

    test "unknown label keys raise" do
      assert_raise ArgumentError, ~r/unknown nav_buddy2 label/, fn ->
        render_nav(%{labels: %{skip_to_contnet: "typo"}})
      end
    end
  end

  test "the command palette can be turned off" do
    assert count(render_nav(%{}), "[x-data='nb2Palette']") == 1
    assert count(render_nav(%{command_palette: false}), "[x-data='nb2Palette']") == 0
  end

  test "aria-current marks only the current page" do
    hrefs =
      render_nav(%{current_path: "/projects/archived/2025"})
      |> attr(~s(a[aria-current="page"]), "href")
      |> Enum.uniq()

    assert hrefs == ["/projects/archived/2025"]
  end

  test "a parent link is not current on its child's page, in any renderer (regression)" do
    html = render_nav(%{current_path: "/projects/archived/2025"})

    refute html |> attr(~s(a[aria-current="page"]), "href") |> Enum.member?("/projects/archived")

    # Every disclosure for "Archived" (rail flyout, panel, drawer) is open...
    expanded = attr(html, ~s(button[aria-label="Show pages under Archived"]), "aria-expanded")
    assert length(expanded) == 3
    assert Enum.all?(expanded, &(&1 == "true"))

    # ...and stays closed when Archived itself is the current page.
    on_parent = render_nav(%{current_path: "/projects/archived"})

    assert on_parent |> attr(~s(a[aria-current="page"]), "href") |> Enum.uniq() == [
             "/projects/archived"
           ]

    assert on_parent
           |> attr(~s(button[aria-label="Show pages under Archived"]), "aria-expanded")
           |> Enum.all?(&(&1 == "false"))
  end

  test "disclosure groups carry the server's open state outside their Alpine expression" do
    for path <- ["/", "/projects/archived", "/projects/archived/2025"] do
      html = render_nav(%{current_path: path})
      groups = query(html, "[data-nb2-open]")

      assert Enum.count(groups) > 0

      for group <- groups do
        # A constant expression, so LiveView patches never re-initialise it;
        # liveSocketDom() follows data-nb2-open changes instead.
        assert LazyHTML.attribute(group, "x-data") == ["{ open: $el.dataset.nb2Open === 'true' }"]

        [server_open] = LazyHTML.attribute(group, "data-nb2-open")

        toggles =
          group |> LazyHTML.query("[aria-expanded]") |> LazyHTML.attribute("aria-expanded")

        assert hd(toggles) == server_open, "at #{path}: toggle and data-nb2-open disagree"
      end
    end
  end

  test "a child linking to the same page as its parent is never hidden in a closed group" do
    sidebars = [
      %Sidebar{
        id: :reports,
        title: "Reports",
        sections: [
          %Section{
            items: [
              %Item{
                label: "Reports",
                to: "/reports",
                children: [
                  %Item{label: "Overview", to: "/reports"},
                  %Item{label: "Traffic", to: "/reports/traffic"}
                ]
              }
            ]
          }
        ]
      }
    ]

    html = render_nav(%{sidebars: sidebars, current_path: "/reports", rail: true})
    expanded = attr(html, ~s(button[aria-label="Show pages under Reports"]), "aria-expanded")

    assert expanded != []
    assert Enum.all?(expanded, &(&1 == "true"))
  end

  test "a sign-out link is never the current page" do
    sidebars = [
      %Sidebar{
        id: :account,
        title: "Account",
        sections: [
          %Section{
            items: [
              %Item{label: "Profile", to: "/account"},
              %Item{label: "Sign out", to: "/account", method: :delete}
            ]
          }
        ]
      }
    ]

    html = render_nav(%{sidebars: sidebars, current_path: "/account"})

    assert html
           |> query(~s(a[aria-current="page"]))
           |> Enum.all?(&(LazyHTML.attribute(&1, "data-method") == []))

    assert count(html, ~s(a[data-method="delete"][aria-current])) == 0
    assert count(html, ~s(a[aria-current="page"])) > 0
  end

  test "on a page below a link that is not in the nav, nothing is current but the trail is" do
    html = render_nav(%{current_path: "/projects/archived/2025/q3"})

    assert count(html, "[aria-current='page']") == 0
    # the breadcrumb ends with a link up to the closest page in the nav
    assert attr(html, ~s(nav[aria-label="Breadcrumb"] a), "href") ==
             ["/projects/archived", "/projects/archived/2025"]

    # the closest entry's row is still highlighted (it is active)
    assert html
           |> attr(~s(a[href="/projects/archived/2025"]), "class")
           |> Enum.any?(&(&1 =~ "bg-primary/10"))
  end

  test "renders without sidebars" do
    html = render_nav(%{sidebars: []})
    assert count(html, "#page-content") == 1
    assert count(html, "[data-nb2-rail]") == 0
  end

  test "slots render" do
    assigns = %{}

    html =
      rendered_to_string(~H"""
      <NavBuddy2.Nav.nav sidebars={[]} current_path="/">
        <:brand><span class="brand-mark">Acme</span></:brand>
        <:user_menu><span class="user-menu">Ada</span></:user_menu>
        <:header_actions><button class="header-action">Theme</button></:header_actions>
        <:sidebar_footer><span class="panel-footer">v1</span></:sidebar_footer>
        <p id="page-content">Body</p>
      </NavBuddy2.Nav.nav>
      """)

    assert count(html, ".brand-mark") >= 1
    assert count(html, ".user-menu") == 1
    assert count(html, ".header-action") == 1
    assert count(html, ".panel-footer") == 1
    assert count(html, "#page-content") == 1
  end
end
