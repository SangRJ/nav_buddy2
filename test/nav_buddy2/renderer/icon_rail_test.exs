defmodule NavBuddy2.Renderer.IconRailTest do
  use ExUnit.Case, async: true
  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias NavBuddy2.{Item, Section, Sidebar}
  alias NavBuddy2.Renderer.IconRail

  @evil "It's \"x\" \\ </script>"

  defp item(label, to, opts \\ []),
    do: struct!(Item, Keyword.merge([label: label, to: to], opts))

  defp sidebar(id, title, items, opts \\ []) do
    struct!(
      Sidebar,
      Keyword.merge(
        [
          id: id,
          title: title,
          icon: "hero-home",
          sections: [%Section{title: "Sec", items: items}]
        ],
        opts
      )
    )
  end

  defp render(sidebars, extra \\ %{}) do
    assigns = Map.merge(%{id: "nb", sidebars: sidebars, current_path: "/a"}, extra)

    render_component(&IconRail.render/1, assigns)
  end

  defp q(html, sel), do: html |> LazyHTML.from_fragment() |> LazyHTML.query(sel)

  defp multi(id \\ :multi),
    do:
      sidebar(id, "Multi", [
        item("A", "/a"),
        item("Group", nil,
          children: [item("B", "/b", children: [item("Deep", "/deep", badge: "3")])]
        )
      ])

  test "simple link sidebar renders a link and no flyout" do
    html = render([sidebar(:one, "One", [item("Only", "/one")])])
    assert [_] = q(html, "a[aria-label='One'][data-phx-link='redirect']") |> Enum.to_list()
    assert Enum.count(q(html, "[x-data='nb2Flyout']")) == 0
    assert Enum.count(q(html, "button")) == 0
  end

  test "multi sidebar renders button and flyout with matching ids" do
    html = render([multi()])

    [controls] =
      q(html, "button[data-nb2-sidebar-id='multi']") |> LazyHTML.attribute("aria-controls")

    assert Enum.count(q(html, "[id='#{controls}']")) == 1
    assert Enum.count(q(html, "[x-data='nb2Flyout']")) == 1
    assert LazyHTML.attribute(q(html, "button[data-nb2-sidebar-id]"), "aria-label") == ["Multi"]
  end

  test "bottom sidebars come after the spacer" do
    html =
      render([
        sidebar(:bot, "Bottom", [item("X", "/x"), item("Y", "/y")], position: :bottom),
        sidebar(:top, "Top", [item("Z", "/z"), item("W", "/w")])
      ])

    assert {t, _} = :binary.match(html, "data-nb2-sidebar-id=\"top\"")
    assert {s, _} = :binary.match(html, "flex-1")
    assert {b, _} = :binary.match(html, "data-nb2-sidebar-id=\"bot\"")
    assert t < s and s < b
  end

  test "brand precedence: slot, logo, default mark" do
    slot = [%{__slot__: :brand, inner_block: fn _, _ -> "SLOTBRAND" end}]
    sb = [multi()]
    assert render(sb, %{brand: slot, logo: "LOGO"}) =~ "SLOTBRAND"
    refute render(sb, %{brand: slot, logo: "LOGO"}) =~ "LOGO"
    assert render(sb, %{logo: "LOGO"}) =~ "LOGO"
    assert render(sb) =~ ">NB<"
    refute render(sb, %{logo: "LOGO"}) =~ ">NB<"
  end

  test "odd sidebar ids give safe dom ids; raw id only in data attribute" do
    html = render([multi("my settings!")])
    assert html =~ ~s(data-nb2-sidebar-id="my settings!")
    [controls] = q(html, "button[data-nb2-sidebar-id]") |> LazyHTML.attribute("aria-controls")
    assert controls =~ ~r/^[A-Za-z0-9_-]+$/
    assert length(String.split(html, "my settings!")) == 2
  end

  test "labels never appear inside x-* attributes and output is well formed" do
    s = sidebar(:e, @evil, [item(@evil, "/e", children: [item(@evil, "/e2")]), item("o", "/o")])
    html = render([s])

    xattrs =
      Regex.scan(~r/\sx-[\w:.-]+="([^"]*)"/, html) |> Enum.map(&List.last/1) |> Enum.join(" ")

    refute xattrs =~ "It"
    refute xattrs =~ "script"
    refute html =~ "</script>"
    assert Enum.count(q(html, "nav")) == 1
  end

  test "deep children render with unique ids and valid aria-controls" do
    html = render([multi()], %{current_path: "/zzz"})
    assert html =~ "Deep"
    assert html =~ ~r{>\s*3\s*</}
    ids = Regex.scan(~r/\sid="([^"]+)"/, html) |> Enum.map(&List.last/1)
    assert ids == Enum.uniq(ids)

    for c <- q(html, "button[aria-controls]") |> LazyHTML.attribute("aria-controls") do
      assert c in ids
    end
  end

  test "aria-current only on the current page, and open state follows it" do
    html = render([multi()], %{current_path: "/deep"})
    assert [_] = q(html, "a[aria-current='page']") |> Enum.to_list()
    assert q(html, "a[aria-current='page']") |> LazyHTML.text() =~ "Deep"
    assert html =~ ~s(data-open="true")
    assert html =~ "bg-primary text-primary-content"

    closed = render([multi()], %{current_path: "/zzz"})
    refute closed =~ ~s(data-open="true")
    assert Enum.count(q(closed, "[aria-current]")) == 0
  end

  test "sidebar buttons: aria-current only for the section holding the current page, aria-pressed for the panel" do
    html =
      render([multi(:first), sidebar(:second, "Second", [item("X", "/x"), item("Y", "/y")])], %{
        current_path: "/deep"
      })

    assert q(html, "button[aria-current]") |> LazyHTML.attribute("data-nb2-sidebar-id") == [
             "first"
           ]

    assert q(html, "button[aria-current]") |> LazyHTML.attribute("aria-current") == ["true"]

    # Which sidebar the panel shows is a pressed state, not "current".
    refute html =~ "x-bind:aria-current"
    assert length(Regex.scan(~r/<button[^>]* x-bind:aria-pressed=/, html)) == 2

    assert Enum.count(q(render([multi()], %{current_path: "/zzz"}), "button[aria-current]")) == 0
  end

  test "link kinds" do
    s =
      sidebar(:k, "K", [
        item("Ext", "https://example.com", target: "_blank"),
        item("Out", "/out", method: :delete)
      ])

    html = render([s])
    assert html =~ ~s(rel="noopener noreferrer")
    assert html =~ ~s(data-method="delete")
  end

  test "open_by_default and empty sidebars" do
    s = sidebar(:o, "O", [item("P", "/p", open_by_default: true, children: [item("C", "/c")])])
    assert render([s]) =~ ~s(data-open="true")
    assert render([]) =~ "data-nb2-rail"
  end
end
