defmodule NavBuddy2.MixProject do
  use Mix.Project

  @version "0.4.0"

  # CI sets this to test the lowest supported LiveView (see .github/workflows/ci.yml).
  # An empty value counts as unset.
  @live_view_override System.get_env("NAV_BUDDY2_LIVE_VIEW", "")
  @live_view_requirement if(@live_view_override == "",
                           do: "~> 0.20.17 or ~> 1.0",
                           else: @live_view_override
                         )
  @source_url "https://github.com/SangRJ/nav_buddy2"

  def project do
    [
      app: :nav_buddy2,
      version: @version,
      elixir: "~> 1.15",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      description: description(),
      package: package(),
      docs: docs(),
      name: "NavBuddy2",
      source_url: @source_url
    ]
  end

  def application do
    [
      extra_applications: [:logger]
    ]
  end

  defp deps do
    [
      {:phoenix_live_view, @live_view_requirement},
      {:lazy_html, ">= 0.1.0", only: :test},
      {:ex_doc, "~> 0.30", only: :dev, runtime: false}
    ] ++ old_live_view_test_deps()
  end

  # LiveView 0.20's test helpers parse HTML with Floki (1.x uses LazyHTML).
  defp old_live_view_test_deps do
    if @live_view_override == "", do: [], else: [{:floki, ">= 0.30.0", only: :test}]
  end

  defp description do
    """
    Permission-aware, multi-layout navigation engine for Phoenix LiveView.
    Supports sidebar, horizontal, mobile drawer, and command palette layouts
    with daisyUI theming and Alpine.js animations.
    """
  end

  defp package do
    [
      licenses: ["MIT"],
      links: %{
        "GitHub" => @source_url
      },
      files:
        ~w(lib assets/nav_buddy2.js assets/nav_buddy2.css package.json .formatter.exs mix.exs README.md CHANGELOG.md LICENSE),
      maintainers: ["Sang Rogers"]
    ]
  end

  defp docs do
    [
      main: "readme",
      source_ref: "v#{@version}",
      extras: ["README.md", "CHANGELOG.md"],
      groups_for_modules: [
        Components: [NavBuddy2.Nav, NavBuddy2.Icon],
        "Navigation tree": [NavBuddy2.Sidebar, NavBuddy2.Section, NavBuddy2.Item],
        Integration: [NavBuddy2.Hooks, NavBuddy2.Labels, NavBuddy2.PermissionResolver],
        Internals: [NavBuddy2.Active, NavBuddy2.Permissions, NavBuddy2.Resolver]
      ]
    ]
  end
end
