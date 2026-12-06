defmodule NavBuddy2.Renderer.HorizontalTest do
  use ExUnit.Case, async: true

  import Phoenix.Component, only: [sigil_H: 2]
  import Phoenix.LiveViewTest, only: [render_component: 2]
  alias NavBuddy2.{Item, Section, Sidebar}
  alias NavBuddy2.Renderer.Horizontal

  @evil ~s(O'Brien "q" \\ </script>)

  defp sidebars do
    [
      %Sidebar{
        id: :home,
        title: "Home",
        icon: "hero-home",
        sections: [%Section{items: [%Item{label: "Overview", to: "/"}]}]
      },
      %Sidebar{
        id: :work,
        title: "Work",
        icon: "hero-folder",
        sections: [
          %Section{
            title: "Projects",
            items: [
              %Item{
                label: "All",
                to: "/projects",
                badge: "3",
                children: [
                  %Item{
                    label: "Child",
                    to: "/projects/child",
                    children: [%Item{label: "Grandchild", to: "/projects/child/gc"}]
                  }
                ]
              },
              %Item{label: "Docs", to: "https://x.test", target: "_blank"},
              %Item{label: "Out", to: "/out", method: :delete},
              %Item{label: @evil, to: "/evil"}
            ]
          }
        ]
      },
      %Sidebar{
        id: :more,
        title: "More",
        icon: "hero-cog-6-tooth",
        sections: [%Section{items: [%Item{label: "A", to: "/a"}, %Item{label: "B", to: "/b"}]}]
      }
    ]
  end

  defp html(extra \\ %{}) do
    assigns =
      Map.merge(
        %{id: "nb", sidebars: sidebars(), current_path: "/projects/child", breadcrumbs: []},
        extra
      )

    render_component(&Horizontal.render/1, assigns)
  end

  defp q(html, sel), do: html |> LazyHTML.from_fragment() |> LazyHTML.query(sel)
  defp count(html, sel), do: html |> q(sel) |> Enum.count()
  defp attr(html, sel, name), do: html |> q(sel) |> LazyHTML.attribute(name)

  @crumbs [
    %{label: "Work", to: nil, current: false},
    %{label: "All", to: "/projects", current: false},
    %{label: "Child", to: "/projects/child", current: true}
  ]

  test "breadcrumbs: links, aria-current on last, muted text when no link" do
    h = html(%{breadcrumbs: @crumbs})
    assert count(h, ~s(nav[aria-label="Breadcrumb"] ol li)) == 3
    assert count(h, ~s(nav[aria-label="Breadcrumb"] a[data-phx-link="redirect"])) == 1
    assert attr(h, ~s([aria-current="page"]), "class") |> hd() =~ "font-semibold"

    assert q(h, ~s(nav[aria-label="Breadcrumb"] [aria-current="page"])) |> LazyHTML.text() ==
             "Child"

    assert count(h, "h1") == 0
  end

  test "breadcrumbs: a last crumb that is not the current page links up, without aria-current" do
    # e.g. /projects/child/42, a page below "Child" that is not in the navigation
    crumbs = List.update_at(@crumbs, -1, &%{&1 | current: false})
    h = html(%{breadcrumbs: crumbs})

    assert count(h, ~s(nav[aria-label="Breadcrumb"] [aria-current])) == 0

    assert attr(h, ~s(nav[aria-label="Breadcrumb"] a[data-phx-link="redirect"]), "href") ==
             ["/projects", "/projects/child"]

    assert attr(h, ~s(nav[aria-label="Breadcrumb"] a[href="/projects/child"]), "class") |> hd() =~
             "font-semibold"
  end

  test "no breadcrumb nav when empty" do
    h = html()
    assert count(h, ~s(nav[aria-label="Breadcrumb"])) == 0
  end

  test "collapse toggle points at the panel and carries both labels" do
    h = html()
    sel = "button[aria-controls=nb-panel]"
    assert count(h, sel) == 1
    assert attr(h, sel, "data-label-expand") == ["Expand sidebar"]
    assert attr(h, sel, "data-label-collapse") == ["Collapse sidebar"]
    assert attr(h, sel, "aria-label") == ["Collapse sidebar"]
  end

  test "hamburger controls the drawer" do
    h = html()
    assert attr(h, ~s(button[aria-haspopup="dialog"]), "aria-controls") == ["nb-drawer"]
    assert attr(h, ~s(button[aria-haspopup="dialog"]), "aria-label") == ["Open menu"]
  end

  test "dropdown per multi-item sidebar with aria-controls to an existing menu id" do
    h = html()
    buttons = q(h, ~s(nav[aria-label="Main navigation"] button[aria-controls]))
    assert Enum.count(buttons) == 2

    for id <- LazyHTML.attribute(buttons, "aria-controls") do
      assert count(h, "[id=#{id}]") == 1
    end

    assert attr(h, "button[aria-controls=nb-top-menu-1]", "x-on:click") ==
             ["openMenu = openMenu === 1 ? null : 1"]
  end

  test "simple-link sidebar is a plain link, not a dropdown" do
    h = html()
    assert count(h, ~s(nav[aria-label="Main navigation"] > ul > li > a[href="/"])) == 1
    first = q(h, ~s(nav[aria-label="Main navigation"] > ul > li:first-child))
    assert first |> LazyHTML.query("button") |> Enum.count() == 0
  end

  test "children nested at any depth, items, sections, badges and link kinds" do
    h = html()
    assert count(h, "#nb-top-menu-1 li.menu-title") == 1
    assert count(h, "#nb-top-menu-1 ul ul a[href='/projects/child']") == 1
    assert count(h, "#nb-top-menu-1 ul ul ul a[href='/projects/child/gc']") == 1
    assert q(h, "#nb-top-menu-1 .badge") |> LazyHTML.text() =~ "3"
    assert attr(h, "#nb-top-menu-1 a[href='https://x.test']", "rel") == ["noopener noreferrer"]
    assert attr(h, "#nb-top-menu-1 a[href='/out']", "data-method") == ["delete"]
    assert attr(h, "#nb-top-menu-1 a[href='/projects/child']", "aria-current") == ["page"]
    assert count(h, ~s(#nb-top-menu-1 a[href='/projects/child/gc'][aria-current])) == 0
  end

  test "slots render once" do
    assigns = %{}

    brand = [%{__slot__: :brand, inner_block: fn _, _ -> ~H(<b id="b1">Brand</b>) end}]
    actions = [%{__slot__: :actions, inner_block: fn _, _ -> ~H(<i id="a1">Act</i>) end}]
    user = [%{__slot__: :user_menu, inner_block: fn _, _ -> ~H(<u id="u1">Me</u>) end}]
    h = html(%{brand: brand, actions: actions, user_menu: user})
    for id <- ~w(b1 a1 u1), do: assert(count(h, "##{id}") == 1)
    assert count(h, "span.bg-primary") == 0
  end

  test "default brand mark and logo fallback" do
    assert html() |> q("span.bg-primary") |> LazyHTML.text() == "NB"
    assert html(%{logo: "LOGO"}) =~ "LOGO"
  end

  test "command palette button and its toggle" do
    h = html()
    assert count(h, ~s(button[aria-keyshortcuts="Control+K Meta+K"])) == 1
    assert q(h, "kbd") |> LazyHTML.text() == "Ctrl K"
    assert count(html(%{command_palette: false}), "kbd") == 0
  end

  test "layout switcher and its toggle" do
    h = html()

    assert attr(h, "button[x-on\\:click='$store.nav.toggleLayout()']", "aria-label") ==
             ["Switch to top navigation"]

    assert count(
             html(%{layout_switcher: false}),
             "button[x-on\\:click='$store.nav.toggleLayout()']"
           ) == 0
  end

  test "layout hook classes" do
    h = html()
    assert count(h, ".nb2-when-sidebar") == 1
    assert count(h, ".nb2-when-topnav") == 1
  end

  test "ids are unique" do
    ids = html() |> q("[id]") |> LazyHTML.attribute("id")
    assert ids == Enum.uniq(ids)
  end

  test "hostile labels never reach Alpine attributes and output is well-formed" do
    h = html(%{breadcrumbs: [%{label: @evil, to: nil}]})
    refute h =~ "</script>"

    for {name, value} <-
          h
          |> LazyHTML.from_fragment()
          |> LazyHTML.query("*")
          |> Enum.flat_map(&LazyHTML.attributes/1),
        String.starts_with?(name, "x-") or String.starts_with?(name, "@") do
      refute value =~ "Brien"
    end
  end

  test "empty sidebars render" do
    h = html(%{sidebars: []})
    assert count(h, "header") == 1
    assert count(h, ~s(nav[aria-label="Main navigation"] li)) == 0
  end
end
