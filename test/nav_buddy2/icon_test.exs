defmodule NavBuddy2.IconTest do
  # Changes application env (the icon renderer), so it cannot run concurrently.
  use ExUnit.Case, async: false

  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias NavBuddy2.{Icon, Item, Section, Sidebar}

  defmodule CustomIcon do
    use Phoenix.Component

    def render(assigns) do
      ~H"""
      <svg data-icon={@name} class={@class}></svg>
      """
    end
  end

  setup do
    previous = Application.get_env(:nav_buddy2, :icon_renderer)
    Application.delete_env(:nav_buddy2, :icon_renderer)

    on_exit(fn ->
      if previous,
        do: Application.put_env(:nav_buddy2, :icon_renderer, previous),
        else: Application.delete_env(:nav_buddy2, :icon_renderer)
    end)
  end

  describe "name/1" do
    test "uses strings as they are" do
      assert Icon.name("hero-folder") == "hero-folder"
      assert Icon.name("hero-cog-6-tooth-mini") == "hero-cog-6-tooth-mini"
    end

    test "turns atoms into Heroicons class names" do
      assert Icon.name(:home) == "hero-home"
      assert Icon.name(:cog_6_tooth) == "hero-cog-6-tooth"
    end
  end

  describe "icon/1" do
    test "renders a decorative Heroicons span by default" do
      html = render_component(&Icon.icon/1, name: :chart_bar, class: "size-4")
      assert html =~ ~s(class="hero-chart-bar size-4")
      assert html =~ ~s(aria-hidden="true")
      assert html =~ "<span"
    end

    test "passes extra attributes through" do
      html = render_component(&Icon.icon/1, name: "hero-home", "data-test": "x")
      assert html =~ ~s(data-test="x")
    end

    test "uses the configured renderer" do
      Application.put_env(:nav_buddy2, :icon_renderer, &CustomIcon.render/1)

      html = render_component(&Icon.icon/1, name: :home, class: "size-6")
      assert html =~ ~s(<svg data-icon="hero-home" class="size-6">)
      assert html =~ ~s(aria-hidden="true")
    end

    test "raises on an invalid renderer" do
      Application.put_env(:nav_buddy2, :icon_renderer, :not_a_function)

      assert_raise ArgumentError, ~r/1-arity function/, fn ->
        render_component(&Icon.icon/1, name: :home)
      end
    end
  end

  describe "classes/1" do
    test "lists the unique icon classes of a tree, at any depth" do
      sidebars = [
        %Sidebar{
          id: :a,
          title: "A",
          icon: :home,
          sections: [
            %Section{
              items: [
                %Item{
                  label: "One",
                  icon: "hero-folder",
                  children: [
                    %Item{
                      label: "Two",
                      icon: :document_text,
                      children: [%Item{label: "Three", icon: :home}]
                    }
                  ]
                },
                %Item{label: "No icon", to: "/x"}
              ]
            }
          ]
        }
      ]

      assert Icon.classes(sidebars) == ["hero-document-text", "hero-folder", "hero-home"]
    end
  end
end
