defmodule NavBuddy2.Icon do
  @moduledoc """
  Icon component used by every renderer.

  ## Icon names

  An icon can be given as a **string** or an **atom**:

    * a string is used as-is, e.g. `"hero-folder"` or `"hero-cog-6-tooth-mini"`.
      Prefer strings: Tailwind's scanner can see them in your source, so the
      `hero-*` classes are generated without safelisting.
    * an atom is converted to a Heroicons class name: `:cog_6_tooth` becomes
      `"hero-cog-6-tooth"`. Tailwind cannot see names built at runtime, so atoms
      need the classes listed with `@source inline(...)` (see `classes/1`).

  ## Rendering

  With no configuration, icons render the way Phoenix's `CoreComponents.icon/1`
  renders Heroicons: `<span class="hero-name ..." aria-hidden="true"></span>`.
  That works out of the box with the Heroicons Tailwind plugin that Phoenix
  1.7+ apps ship with.

  To use another icon system, configure a renderer. It receives a map with a
  `:name` (the string name) and a `:class`:

      config :nav_buddy2, icon_renderer: &MyAppWeb.CoreComponents.icon/1

  Icons are decorative (labels always carry the meaning), so they are hidden
  from assistive technology.
  """

  use Phoenix.Component

  attr(:name, :any, required: true, doc: "Icon name: a string used as-is, or an atom (Heroicons)")
  attr(:class, :any, default: "size-5", doc: "CSS classes for the icon")
  attr(:rest, :global)

  def icon(assigns) do
    assigns = assign(assigns, :icon_name, name(assigns.name))

    case Application.get_env(:nav_buddy2, :icon_renderer) do
      nil ->
        ~H"""
        <span class={[@icon_name, @class]} aria-hidden="true" {@rest}></span>
        """

      renderer when is_function(renderer, 1) ->
        assigns = assign(assigns, :renderer, renderer)

        ~H"""
        <span class="contents" aria-hidden="true">
          <%= @renderer.(Map.merge(@rest, %{name: @icon_name, class: @class})) %>
        </span>
        """

      other ->
        raise ArgumentError,
              "nav_buddy2 :icon_renderer must be a 1-arity function, got: #{inspect(other)}"
    end
  end

  @doc """
  Returns the icon class name for an icon given as a string or an atom.

      iex> NavBuddy2.Icon.name(:cog_6_tooth)
      "hero-cog-6-tooth"

      iex> NavBuddy2.Icon.name("hero-folder")
      "hero-folder"
  """
  @spec name(atom() | String.t()) :: String.t()
  def name(name) when is_binary(name), do: name

  def name(name) when is_atom(name) and not is_nil(name) do
    "hero-" <> (name |> Atom.to_string() |> String.replace("_", "-"))
  end

  @doc """
  Returns the sorted, unique icon class names used by a navigation tree.

  Useful to generate a Tailwind safelist when icons are given as atoms:

      NavBuddy2.Icon.classes(MyAppWeb.Navigation.sidebars()) |> Enum.join(" ")
      # paste into: @source inline("...");
  """
  @spec classes(list(NavBuddy2.Sidebar.t())) :: [String.t()]
  def classes(sidebars) when is_list(sidebars) do
    sidebars
    |> Enum.flat_map(fn sidebar ->
      [
        sidebar.icon
        | Enum.flat_map(sidebar.sections, &Enum.flat_map(&1.items, fn i -> item_icons(i) end))
      ]
    end)
    |> Enum.reject(&is_nil/1)
    |> Enum.map(&name/1)
    |> Enum.uniq()
    |> Enum.sort()
  end

  defp item_icons(item), do: [item.icon | Enum.flat_map(item.children, &item_icons/1)]
end
