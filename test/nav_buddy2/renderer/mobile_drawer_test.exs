defmodule NavBuddy2.Renderer.MobileDrawerTest do
  use ExUnit.Case, async: true
  import Phoenix.Component, only: [sigil_H: 2]
  import Phoenix.LiveViewTest

  alias NavBuddy2.{Item, Section, Sidebar}
  alias NavBuddy2.Renderer.MobileDrawer

  @evil ~s(Evil ' " \\ </script> label)

  defp item(label), do: item(label, [])
  defp item(label, opts), do: struct!(Item, [label: label, to: "/#{label}"] ++ opts)

  defp sidebars do
    [
      %Sidebar{
        id: :main,
        title: "Main",
        icon: "hero-home",
        sections: [
          %Section{
            title: "First",
            items: [
              item("Alpha", children: [item("Alpha One", children: [item("Alpha Deep")])]),
              item("Beta")
            ]
          },
          %Section{
            title: "Second",
            items: [
              item("Gamma", children: [item("Gamma One")]),
              item("Delta", to: nil, children: [item("Delta One")])
            ]
          }
        ]
      },
      %Sidebar{
        id: :other,
        title: "Other",
        sections: [%Section{items: [item("Epsilon")]}]
      }
    ]
  end

  defp draw(overrides) do
    assigns = Keyword.merge([id: "nav", sidebars: sidebars(), current_path: "/nope"], overrides)

    render_component(&MobileDrawer.render/1, assigns)
  end

  defp q(html, sel), do: html |> LazyHTML.from_fragment() |> LazyHTML.query(sel)
  defp attr(html, sel, name), do: html |> q(sel) |> LazyHTML.attribute(name)

  test "dialog semantics" do
    html = draw([])
    assert attr(html, "[role=dialog]", "aria-modal") == ["true"]
    assert attr(html, "[role=dialog]", "aria-label") == ["Navigation"]
    assert attr(html, "[role=dialog]", "id") == ["nav-drawer"]
    assert attr(html, "[role=dialog]", "x-nb2-trap.noscroll") == ["open"]
    assert attr(html, "[role=dialog]", "x-cloak") != []
    assert attr(html, "nav", "aria-label") == ["Navigation"]
  end

  test "root listens for toggle and page loading events" do
    html = draw([])
    assert html =~ "nav-buddy2:toggle-mobile-drawer.window"
    assert html =~ "phx:page-loading-start.window"
  end

  test "close button is labelled and closes" do
    html = draw(labels: Map.put(NavBuddy2.Labels.defaults(), :close_menu, "Fermer"))
    assert attr(html, "button[aria-label=Fermer]", "x-on:click") == ["open = false"]
  end

  test "renders every sidebar, section and item" do
    html = draw([])
    assert html |> q("h2") |> LazyHTML.text() =~ "Main"
    assert html |> q("h2") |> LazyHTML.text() =~ "Other"
    assert html |> q("h3") |> LazyHTML.text() =~ "First"
    assert html |> q("h3") |> LazyHTML.text() =~ "Second"
    text = html |> q("nav") |> LazyHTML.text()

    for l <- ~w(Alpha Beta Gamma Delta Epsilon), do: assert(text =~ l)
    assert text =~ "Alpha Deep"
    assert text =~ "Gamma One"
    assert text =~ "Delta One"
  end

  test "disclosure ids are unique across sections of the same sidebar" do
    html = draw([])
    ids = attr(html, "[id]", "id")
    assert length(ids) == length(Enum.uniq(ids))

    controls = attr(html, "button[aria-controls]", "aria-controls")
    # Alpha, Alpha One, Gamma, Delta
    assert length(controls) == 4
    assert length(Enum.uniq(controls)) == 4
    for c <- controls, do: assert(c in ids)
  end

  test "items at the same position in different sections get different ids" do
    s = [
      %Sidebar{
        id: :a,
        title: "A",
        sections: [
          %Section{items: [item("One", children: [item("x")])]},
          %Section{items: [item("Two", children: [item("y")])]}
        ]
      }
    ]

    html = draw(sidebars: s)
    controls = attr(html, "button[aria-controls]", "aria-controls")
    assert length(Enum.uniq(controls)) == 2
  end

  test "links close the drawer" do
    html = draw([])
    clicks = attr(html, "a", "x-on:click")
    assert length(clicks) >= 7
    assert Enum.all?(clicks, &(&1 =~ "close-drawer"))
    assert html =~ ~s(x-on:nav-buddy2:close-drawer="open = false")
  end

  test "deep children are rendered inside nested lists" do
    html = draw([])
    assert q(html, "li li li a") |> LazyHTML.text() =~ "Alpha Deep"
  end

  test "navigate links, target and method links" do
    items = [
      item("Home"),
      item("Ext", to: "https://example.com", target: "_blank"),
      item("Out", to: "/logout", method: :delete)
    ]

    html = draw(sidebars: [%Sidebar{id: :a, title: "A", sections: [%Section{items: items}]}])
    assert attr(html, "a[data-phx-link=redirect]", "href") == ["/Home"]
    assert attr(html, "a[target=_blank]", "rel") == ["noopener noreferrer"]
    assert attr(html, "a[data-method=delete]", "href") == ["/logout"]
  end

  test "aria-current only on the current page" do
    html = draw(current_path: "/Beta")
    assert attr(html, "[aria-current]", "aria-current") == ["page"]
    assert html |> q("[aria-current]") |> LazyHTML.text() =~ "Beta"
  end

  test "open_by_default and active descendant open state" do
    html = draw(current_path: "/Alpha Deep")
    opens = attr(html, "[data-open]", "data-open")
    assert Enum.count(opens, &(&1 == "true")) == 2
    assert Enum.count(opens, &(&1 == "false")) == 2

    s = [
      %Sidebar{
        id: :a,
        title: "A",
        sections: [%Section{items: [item("P", open_by_default: true, children: [item("C")])]}]
      }
    ]

    assert attr(draw(sidebars: s), "[data-open]", "data-open") == ["true"]
    assert attr(draw(sidebars: s), "button[aria-expanded]", "aria-expanded") == ["true"]
  end

  test "labels with quotes and script text never reach x-* attributes" do
    s = [
      %Sidebar{
        id: :a,
        title: @evil,
        sections: [
          %Section{title: @evil, items: [item(@evil, children: [item(@evil)])]}
        ]
      }
    ]

    html = draw(sidebars: s)
    refute html =~ "</script>"

    x_attrs =
      Regex.scan(~r/\sx-[\w:.\-]+="([^"]*)"/, html) |> Enum.map(&List.last/1)

    assert x_attrs != []
    for a <- x_attrs, do: refute(a =~ "Evil")
  end

  test "empty sidebars render without crashing" do
    html = draw(sidebars: [])
    assert attr(html, "[role=dialog]", "id") == ["nav-drawer"]
  end

  test "brand slot, logo and default mark" do
    assert draw([]) =~ ">NB<"
    assert draw(logo: "LOGOTEXT") =~ "LOGOTEXT"
    refute draw(logo: "LOGOTEXT") =~ ">NB<"

    assert Phoenix.LiveViewTest.rendered_to_string(with_brand(%{})) =~ "BRANDSLOT"
  end

  defp with_brand(assigns) do
    ~H"""
    <MobileDrawer.render id="nav" sidebars={[]} current_path="/">
      <:brand>BRANDSLOT</:brand>
    </MobileDrawer.render>
    """
  end
end
