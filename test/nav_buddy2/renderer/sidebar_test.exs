defmodule NavBuddy2.Renderer.SidebarTest do
  use ExUnit.Case, async: true

  import Phoenix.Component, only: [sigil_H: 2]
  import Phoenix.LiveViewTest, only: [render_component: 2, rendered_to_string: 1]

  alias NavBuddy2.{Item, Section, Sidebar}
  alias NavBuddy2.Renderer.Sidebar, as: Panel

  @evil ~s|Evil ' " \\ </script> label|

  defp sidebars do
    [
      %Sidebar{
        id: :main,
        title: "Main",
        icon: "hero-home",
        sections: [
          %Section{
            title: "General",
            items: [
              %Item{label: "Home", to: "/", icon: "hero-home", badge: "3"},
              %Item{
                label: "Reports",
                to: "/reports",
                children: [
                  %Item{label: "Monthly", to: "/reports/monthly"},
                  %Item{
                    label: "Archive",
                    children: [
                      %Item{
                        label: "Old",
                        children: [%Item{label: "Ancient", to: "/reports/archive/old/ancient"}]
                      }
                    ]
                  }
                ]
              },
              %Item{label: "Docs", to: "https://example.com", target: "_blank"},
              %Item{label: "Sign out", to: "/logout", method: :delete}
            ]
          }
        ]
      },
      %Sidebar{
        id: "admin",
        title: "Admin",
        sections: [%Section{items: [%Item{label: "Users", to: "/admin/users"}]}]
      }
    ]
  end

  defp render(overrides \\ []) do
    assigns =
      Map.merge(
        %{
          id: "nb",
          sidebars: sidebars(),
          active_sidebar_id: "main",
          current_path: nil,
          searchable: true,
          labels: NavBuddy2.Labels.defaults(),
          class: nil,
          footer: []
        },
        Map.new(overrides)
      )

    render_component(&Panel.render/1, assigns)
  end

  defp q(html, sel), do: html |> LazyHTML.from_fragment() |> LazyHTML.query(sel)
  defp attr(html, sel, name), do: html |> q(sel) |> LazyHTML.attribute(name)
  defp count(html, sel), do: html |> q(sel) |> Enum.count()

  test "root aside has the panel id and exactly one child" do
    html = render()
    assert attr(html, "aside", "id") == ["nb-panel"]
    assert attr(html, "aside", "aria-label") == ["Sections"]
    assert count(html, "aside > *") == 1
    assert attr(html, "aside > div", "x-data") == ["nb2Filter"]
  end

  test "renders all sidebars, only the active one is not hidden" do
    html = render()
    assert attr(html, "nav[data-nb2-sidebar]", "data-nb2-sidebar") == ["main", "admin"]
    assert count(html, "nav[data-nb2-sidebar=main][hidden]") == 0
    assert count(html, "nav[data-nb2-sidebar=admin][hidden]") == 1

    html = render(active_sidebar_id: "admin")
    assert count(html, "nav[data-nb2-sidebar=main][hidden]") == 1
    assert count(html, "nav[data-nb2-sidebar=admin][hidden]") == 0
  end

  test "navs are labelled by their title" do
    html = render()
    [labelled] = attr(html, "nav[data-nb2-sidebar=main]", "aria-labelledby")
    assert html |> q("##{labelled}") |> LazyHTML.text() |> String.trim() == "Main"
  end

  test "filter input is shown once when searchable and absent otherwise" do
    assert count(render(), "input[type=search]") == 1
    assert count(render(searchable: false), "input[type=search]") == 0
    assert attr(render(), "input[type=search]", "aria-label") == ["Filter navigation"]
  end

  test "renders items, sections, children and grandchildren" do
    html = render()
    text = html |> q("nav[data-nb2-sidebar=main]") |> LazyHTML.text()
    for l <- ~w(General Home Reports Monthly Archive Old Ancient), do: assert(text =~ l)
    assert count(html, "nav[data-nb2-sidebar=main] ul") >= 4
  end

  test "empty sidebars list renders" do
    html = render(sidebars: [])
    assert count(html, "nav") == 0
    assert count(html, "aside") == 1
  end

  test "data-nb2-search includes lowercased descendant labels" do
    html = render()
    searches = attr(html, "nav[data-nb2-sidebar=main] li", "data-nb2-search")
    assert Enum.any?(searches, &(&1 =~ "reports" and &1 =~ "monthly" and &1 =~ "ancient"))
    assert Enum.all?(searches, &(&1 == String.downcase(&1)))

    [section | _] =
      attr(html, "nav[data-nb2-sidebar=main] div[data-nb2-search]", "data-nb2-search")

    assert section =~ "home" and section =~ "ancient"
  end

  test "empty state per sidebar" do
    html = render()
    assert count(html, "nav p[x-cloak]") == 2
    assert html |> q("nav[data-nb2-sidebar=admin] p") |> LazyHTML.text() =~ "No results"
  end

  test "link kinds" do
    html = render()
    assert count(html, "a[href='/'][data-phx-link=redirect]") == 1
    assert attr(html, "a[href='https://example.com']", "rel") == ["noopener noreferrer"]
    assert attr(html, "a[href='https://example.com']", "target") == ["_blank"]
    assert attr(html, "a[href='/logout']", "data-method") == ["delete"]
  end

  test "badge renders" do
    assert render() |> q("span.badge") |> LazyHTML.text() =~ "3"
  end

  test "aria-current only on the current page" do
    html = render(current_path: "/reports/monthly")
    assert count(html, "[aria-current=page]") == 1
    assert attr(html, "[aria-current=page]", "href") == ["/reports/monthly"]
  end

  test "item with both a link and children renders a link and a separate toggle" do
    html = render()
    assert count(html, "a[href='/reports']") == 1
    [id] = attr(html, "button[aria-label='Show pages under Reports']", "aria-controls")
    assert count(html, "##{id}") == 1
    assert count(html, "a[href='/reports'] button") == 0
  end

  test "linkless group is a single button with the label inside" do
    html = render()
    [id] = attr(html, "button[aria-controls$='-0-1-1-children']", "aria-controls")
    assert count(html, "##{id}") == 1
    assert html |> q("button[aria-controls='#{id}']") |> LazyHTML.text() =~ "Archive"
  end

  test "disclosure ids and aria-controls point at existing elements, ids unique" do
    html = render()
    controls = attr(html, "[aria-controls]", "aria-controls")
    assert length(controls) == 3
    for c <- controls, do: assert(count(html, "##{c}") == 1)
    ids = attr(html, "[id]", "id")
    assert ids == Enum.uniq(ids)
  end

  test "groups are closed by default and open with open_by_default" do
    html = render()
    assert Enum.all?(attr(html, ".nb2-collapse", "data-open"), &(&1 == "false"))
    assert count(html, ".nb2-collapse[inert]") == 3

    [s | rest] = sidebars()
    [sec] = s.sections

    items =
      for i <- sec.items, do: if(i.label == "Reports", do: %{i | open_by_default: true}, else: i)

    html = render(sidebars: [%{s | sections: [%{sec | items: items}]} | rest])
    assert "true" in attr(html, ".nb2-collapse", "data-open")
    assert "true" in attr(html, "div[data-nb2-open]", "data-nb2-open")
  end

  test "an active descendant opens every ancestor group" do
    html = render(current_path: "/reports/archive/old/ancient")
    assert attr(html, ".nb2-collapse", "data-open") == ["true", "true", "true"]
    assert count(html, ".nb2-collapse[inert]") == 0
    assert count(html, "[aria-current=page]") == 1
  end

  test "current page that is itself a group does not force it open" do
    html = render(current_path: "/reports")
    assert attr(html, ".nb2-collapse", "data-open") == ["false", "false", "false"]
    assert attr(html, "[aria-current=page]", "href") == ["/reports"]
  end

  test "groups open while filtering" do
    html = render()

    assert attr(html, ".nb2-collapse", "x-bind:data-open") |> Enum.uniq() == [
             "String(open || filtering)"
           ]

    assert attr(html, ".nb2-collapse", "x-bind:inert") |> Enum.uniq() == ["!(open || filtering)"]

    assert "String(open || filtering)" in attr(
             html,
             "button[aria-controls]",
             "x-bind:aria-expanded"
           )
  end

  test "footer slot renders when given" do
    assigns = %{}

    html =
      rendered_to_string(~H"""
      <Panel.render
        id="nb"
        sidebars={[]}
        active_sidebar_id=""
      >
        <:footer><span id="foot">Footer here</span></:footer>
      </Panel.render>
      """)

    assert count(html, "#foot") == 1
    assert count(render(), "#foot") == 0
  end

  test "labels with quotes, backslashes and script tags never reach x-* attributes" do
    [s | rest] = sidebars()

    sidebar = %{
      s
      | title: @evil,
        sections: [
          %Section{
            title: @evil,
            items: [%Item{label: @evil, to: "/e", children: [%Item{label: @evil, to: "/e/c"}]}]
          }
        ]
    }

    html = render(sidebars: [sidebar | rest])

    doc = LazyHTML.from_fragment(html)

    xattrs =
      doc
      |> LazyHTML.query("*")
      |> Enum.flat_map(fn node ->
        node
        |> LazyHTML.attributes()
        |> List.flatten()
        |> Enum.filter(&match?({"x-" <> _, _}, &1))
      end)

    assert xattrs != []
    for {_, v} <- xattrs, do: refute(v =~ "Evil" or v =~ "script" or v =~ "\\")
    refute html =~ "</script> label"
    assert html |> q("h2") |> LazyHTML.text() =~ "</script>"
  end
end
