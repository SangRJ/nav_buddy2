defmodule NavBuddy2.Renderer.CommandPaletteTest do
  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest

  alias NavBuddy2.{Item, Section, Sidebar}
  alias NavBuddy2.Renderer.CommandPalette

  @evil ~s(Bob's "x" \\ </script>)

  defp sidebars do
    [
      %Sidebar{
        id: :main,
        title: "Main",
        icon: :home,
        sections: [
          %Section{
            title: "General",
            items: [
              %Item{label: "Dashboard", to: "/dash", icon: :home},
              %Item{
                label: "Projects",
                to: "/projects",
                children: [
                  %Item{
                    label: "Active",
                    to: "/projects/active",
                    children: [%Item{label: "Deep Page", to: "/projects/active/deep"}]
                  }
                ]
              },
              %Item{label: "Group only", children: [%Item{label: "Inside", to: "/inside"}]},
              %Item{label: "Sign out", to: "/logout", method: :delete},
              %Item{label: "Docs", to: "https://example.com/docs", target: "_blank"},
              %Item{label: @evil, to: "/evil"}
            ]
          }
        ]
      }
    ]
  end

  defp html(sidebars \\ sidebars(), extra \\ %{}) do
    render_component(
      &CommandPalette.render/1,
      Map.merge(%{id: "nb", sidebars: sidebars}, extra)
    )
  end

  defp q(html, sel), do: html |> LazyHTML.from_fragment() |> LazyHTML.query(sel)

  test "one option per navigable entry, including grandchildren" do
    opts = q(html(), "[role=option]")
    labels = opts |> LazyHTML.query("span.font-medium") |> Enum.map(&LazyHTML.text/1)

    assert "Deep Page" in labels
    assert "Inside" in labels
    assert "Dashboard" in labels
    refute "Group only" in labels
    refute "Sign out" in labels
    assert Enum.count(opts) == 7
  end

  test "option ids and indexes follow the scheme" do
    opts = q(html(), "[role=option]")
    ids = LazyHTML.attribute(opts, "id")
    idx = LazyHTML.attribute(opts, "data-nb2-index")

    n = Enum.count(opts)
    assert idx == Enum.map(0..(n - 1), &Integer.to_string/1)
    assert ids == Enum.map(0..(n - 1), &"nb-palette-option-#{&1}")
    assert ids == Enum.uniq(ids)
  end

  test "link kinds" do
    h = html()
    assert q(h, "a[href='/dash'][data-phx-link=redirect]") |> Enum.count() == 1

    ext = q(h, "a[href='https://example.com/docs']")
    assert LazyHTML.attribute(ext, "target") == ["_blank"]
    assert LazyHTML.attribute(ext, "rel") == ["noopener noreferrer"]

    assert q(h, "a[href='https://example.com/docs'] .hero-arrow-top-right-on-square")
           |> Enum.count() == 1
  end

  test "data-nb2-search is lowercased label plus breadcrumb" do
    search = html() |> q("a[href='/projects/active']") |> LazyHTML.attribute("data-nb2-search")
    assert search == ["active main > general > projects > active"]
  end

  test "dialog, combobox and listbox wiring" do
    h = html()
    assert q(h, "[role=dialog][aria-modal=true]") |> Enum.count() == 1
    [list_id] = q(h, "[role=listbox]") |> LazyHTML.attribute("id")
    assert q(h, "[role=combobox]") |> LazyHTML.attribute("aria-controls") == [list_id]
    assert q(h, "#nb-palette[x-data=nb2Palette]") |> Enum.count() == 1
    assert q(h, "[role=status]") |> Enum.count() == 1
  end

  test "never calls pushHistoryPatch" do
    refute html() =~ "pushHistoryPatch"
  end

  test "labels never appear inside x-* attributes and output is well-formed" do
    h = html()
    assert h =~ "Bob&#39;s" or h =~ "Bob's"

    attrs =
      Regex.scan(~r/\sx-[^=\s>]+="([^"]*)"/, h) |> Enum.map(&List.last/1) |> Enum.join(" ")

    refute attrs =~ "Bob"
    refute attrs =~ "script"
    refute h =~ "</script>"
    assert q(h, "[role=option]") |> Enum.count() == 7
  end

  test "empty sidebars render without options" do
    h = html([])
    assert q(h, "[role=option]") |> Enum.count() == 0
    assert q(h, "[role=listbox]") |> Enum.count() == 1
  end

  test "custom labels and class are applied" do
    h =
      html(sidebars(), %{
        labels: Map.put(NavBuddy2.Labels.defaults(), :palette_title, "Jump"),
        class: "my-pal"
      })

    assert q(h, "[role=dialog]") |> LazyHTML.attribute("aria-label") == ["Jump"]
    assert q(h, "#nb-palette.my-pal") |> Enum.count() == 1
  end

  test "all ids are unique" do
    ids = html() |> q("[id]") |> LazyHTML.attribute("id")
    assert ids == Enum.uniq(ids)
  end
end
