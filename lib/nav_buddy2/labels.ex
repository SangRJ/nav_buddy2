defmodule NavBuddy2.Labels do
  @moduledoc """
  User-facing text used by the navigation, overridable for translation.

  Pass a map of overrides to the nav component; anything you leave out falls
  back to the English default:

      <NavBuddy2.Nav.nav
        sidebars={...}
        labels={%{
          search: gettext("Search"),
          palette_placeholder: gettext("Search pages…"),
          skip_to_content: gettext("Skip to content")
        }}
      >

  Labels containing `%{label}` are interpolated with an item label, for
  example `toggle_children: "Show pages under %{label}"`.

  The available keys and defaults are returned by `defaults/0`.
  """

  @defaults %{
    main_navigation: "Main navigation",
    section_navigation: "Sections",
    mobile_navigation: "Navigation",
    breadcrumb: "Breadcrumb",
    skip_to_content: "Skip to content",
    search: "Search",
    filter: "Filter navigation",
    filter_placeholder: "Filter…",
    no_results: "No results",
    palette_title: "Go to page",
    palette_placeholder: "Search pages…",
    palette_navigate: "Navigate",
    palette_open: "Open",
    palette_close: "Close",
    expand_sidebar: "Expand sidebar",
    collapse_sidebar: "Collapse sidebar",
    open_menu: "Open menu",
    close_menu: "Close menu",
    switch_to_horizontal: "Switch to top navigation",
    switch_to_sidebar: "Switch to sidebar navigation",
    toggle_children: "Show pages under %{label}",
    opens_in_new_tab: "opens in a new tab"
  }

  @doc "Returns the default labels."
  @spec defaults() :: %{atom() => String.t()}
  def defaults, do: @defaults

  @doc """
  Merges overrides into the defaults. Accepts `nil`, a map or a keyword list.
  Unknown keys raise, so typos are caught early.
  """
  @spec merge(map() | keyword() | nil) :: %{atom() => String.t()}
  def merge(nil), do: @defaults
  def merge(overrides) when is_list(overrides), do: merge(Map.new(overrides))

  def merge(overrides) when is_map(overrides) do
    case Map.keys(overrides) -- Map.keys(@defaults) do
      [] ->
        Map.merge(@defaults, overrides)

      unknown ->
        raise ArgumentError,
              "unknown nav_buddy2 label(s) #{inspect(unknown)}. Known labels: " <>
                inspect(Map.keys(@defaults) |> Enum.sort())
    end
  end

  @doc """
  Returns the label for `key`, interpolating `%{label}` with `label`.
  """
  @spec t(map(), atom(), String.t() | nil) :: String.t()
  def t(labels, key, label \\ nil) do
    text = Map.get(labels, key) || Map.fetch!(@defaults, key)
    if label, do: String.replace(text, "%{label}", to_string(label)), else: text
  end
end
