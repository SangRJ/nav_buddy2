# NavBuddy2

[![Hex.pm](https://img.shields.io/hexpm/v/nav_buddy2.svg)](https://hex.pm/packages/nav_buddy2)

**Permission-aware, multi-layout navigation for Phoenix LiveView.**

Define your navigation once as plain structs. NavBuddy2 filters it by
permission and renders it as an icon rail with a detail panel, a top bar with
dropdowns, a mobile drawer and a Cmd/Ctrl+K command palette, styled with
daisyUI and driven by Alpine.js.

## Features

- **Sidebar layout**: icon rail plus a collapsible, filterable detail panel.
- **Top navigation layout**: a top bar with dropdown menus. Users switch
  layouts at runtime and the choice is remembered, without a flash on reload.
- **Mobile drawer**: a slide-out dialog with the full tree on small screens.
- **Command palette**: Cmd/Ctrl+K to jump to any page, with keyboard navigation.
- **Breadcrumbs** in the top bar, built from the navigation tree.
- **Permissions** on sidebars, sections, items and children, at any depth.
- **Any depth**: items can have children, grandchildren and so on.
- **Badges, external links, `method: :delete` links** and exact or prefix matching.
- **Accessible**: real links and buttons, `aria-current`, disclosure buttons
  with `aria-expanded`, focus-trapped dialogs, a combobox palette, a skip link
  and reduced-motion support.
- **Translatable**: every piece of UI text can be overridden.
- **LiveView friendly**: the page content renders once inside `<main>`, and
  UI state lives on the client, so LiveViews need no nav event handlers.

## Requirements

- Phoenix LiveView 0.20.17 or later (1.x supported)
- Tailwind CSS v4 and daisyUI 5 (the Phoenix 1.8 defaults)
- Alpine.js 3.13 or later
- Icons: the Heroicons Tailwind plugin that Phoenix apps ship with, or your
  own icon component (see [Icons](#icons))

## Installation

Add the dependency to `mix.exs`:

```elixir
def deps do
  [
    {:nav_buddy2, "~> 0.4.0"}
  ]
end
```

Install Alpine.js in your assets:

```bash
cd assets && npm install alpinejs
```

## Setup

### 1. Define your navigation

```elixir
defmodule MyAppWeb.Navigation do
  alias NavBuddy2.{Item, Section, Sidebar}

  def sidebars do
    [
      %Sidebar{
        id: :home,
        title: "Home",
        icon: "hero-home",
        sections: [
          %Section{
            title: "Overview",
            items: [
              %Item{label: "Dashboard", icon: "hero-squares-2x2", to: "/", exact: true},
              %Item{
                label: "Projects",
                icon: "hero-folder",
                children: [
                  %Item{label: "Active", to: "/projects/active"},
                  %Item{label: "Archived", to: "/projects/archived", badge: 3}
                ]
              }
            ]
          }
        ]
      },
      %Sidebar{
        id: :settings,
        title: "Settings",
        icon: "hero-cog-6-tooth",
        position: :bottom,
        permission: :admin,
        sections: [
          %Section{
            title: "Account",
            items: [
              %Item{label: "Profile", icon: "hero-user", to: "/settings/profile"},
              %Item{label: "Sign out", icon: "hero-arrow-left-start-on-rectangle",
                    to: "/users/log-out", method: :delete}
            ]
          }
        ]
      }
    ]
  end
end
```

`NavBuddy2.build/1` offers the same thing as a keyword-list DSL.

### 2. Track the current path

Add the hook to your `live_session` so `@current_path` is always up to date:

```elixir
live_session :default, on_mount: [NavBuddy2.Hooks] do
  live "/", DashboardLive
  # ...
end
```

For controller-rendered pages, use `@conn.request_path`.

### 3. Render the nav in your layout

```heex
<NavBuddy2.Nav.nav
  sidebars={MyAppWeb.Navigation.sidebars()}
  current_user={@current_user}
  current_path={@current_path}
  main_class="px-4 py-8 sm:px-6 lg:px-8"
>
  <:brand>
    <img src={~p"/images/logo.svg"} class="size-8" alt="" />
    <span class="font-semibold">MyApp</span>
  </:brand>
  <:header_actions>
    <.theme_toggle />
  </:header_actions>
  <:user_menu>
    <.link navigate={~p"/settings/profile"} class="avatar avatar-placeholder">
      <span class="bg-neutral text-neutral-content w-8 rounded-full">AL</span>
    </.link>
  </:user_menu>

  <.flash_group flash={@flash} />
  <%= render_slot(@inner_block) %>
</NavBuddy2.Nav.nav>
```

The nav renders `<main>` itself (with a skip link pointing at it), so do not
wrap the content in another `<main>`.

### 4. Add the styles

In `assets/css/app.css`, after the Tailwind import:

```css
@import "tailwindcss" source(none);
@import "nav_buddy2";
```

This resolves through `NODE_PATH`, which Phoenix 1.8 sets to `deps` for
Tailwind. Without it, import the file by path:

```css
@import "../../deps/nav_buddy2/assets/nav_buddy2.css";
```

The stylesheet tells Tailwind to scan the library's templates, so you need no
`@source` line or safelist for NavBuddy2's own classes and icons.

### 5. Add the JavaScript

In `assets/js/app.js`:

```javascript
import Alpine from "alpinejs"
import NavBuddy2, { liveSocketDom } from "nav_buddy2"

Alpine.plugin(NavBuddy2)
window.Alpine = Alpine
Alpine.start()

const liveSocket = new LiveSocket("/live", Socket, {
  longPollFallbackMs: 2500,
  params: { _csrf_token: csrfToken },
  dom: liveSocketDom()
})
```

`liveSocketDom()` keeps Alpine state (open menus, the palette) intact when
LiveView patches the page, and opens or closes submenus when a live patch
moves the current page into or out of them. If you already pass a `dom` option, wrap it:
`dom: liveSocketDom({ onBeforeElUpdated(from, to) { ... } })`.

`import "nav_buddy2"` resolves through esbuild's `NODE_PATH` (Phoenix sets it
to `deps`). Alternatively, add `"nav_buddy2": "file:../deps/nav_buddy2"` to
`assets/package.json`.

No other Alpine plugins are needed.

## Permissions

Implement `NavBuddy2.PermissionResolver` and configure it:

```elixir
defmodule MyApp.NavPermissions do
  @behaviour NavBuddy2.PermissionResolver

  @impl true
  def can?(user, permission), do: permission in user.permissions
end
```

```elixir
config :nav_buddy2, permission_resolver: MyApp.NavPermissions
```

Sidebars, sections, items and children can all have a `:permission`. The rules:

1. Elements without a permission are always shown.
2. With no resolver configured, everything is shown.
3. With a resolver and `current_user={nil}` (a signed-out visitor), gated
   elements are hidden without calling the resolver.
4. Otherwise `can?/2` decides; only `true` grants access.

The tree is filtered once per render, before any HTML is produced, so hidden
entries never reach the page. Groups and sidebars left empty are removed.

## Icons

Icons can be strings or atoms:

- `"hero-folder"` is used as the CSS class as-is. **Prefer strings**: Tailwind
  sees them in your source and generates the icon classes.
- `:cog_6_tooth` becomes `"hero-cog-6-tooth"`. Tailwind cannot see names built
  at runtime, so list them for Tailwind. `NavBuddy2.Icon.classes/1` returns them:

  ```css
  @source inline("hero-home hero-folder hero-cog-6-tooth");
  ```

To use another icon set, configure a function component. It receives `name`
(the string name) and `class`:

```elixir
config :nav_buddy2, icon_renderer: &MyAppWeb.CoreComponents.icon/1
```

## Layouts and preferences

| Attribute | Default | Effect |
|---|---|---|
| `layout` | `"sidebar"` | `"sidebar"` or `"horizontal"`. Below the `lg` breakpoint the sidebar layout uses the top bar and the drawer. |
| `collapsed` | `false` | Start with the detail panel collapsed (the rail shows flyout menus). |
| `layout_switcher` | `true` | Show the layout toggle in the top bar. |

These are defaults. When a user switches layout or collapses the panel, the
choice is saved in `localStorage` (`nav_buddy2_preferences`) and applied before
first paint on later visits. If your Content Security Policy blocks inline
scripts, pass `csp_nonce={@csp_nonce}`.

Build your own controls with the Alpine store:

```heex
<button type="button" x-on:click="$store.nav.openPalette()">Search</button>
<button type="button" x-on:click="$store.nav.toggleLayout()">Switch layout</button>
```

`$store.nav` offers `layout`, `sidebarCollapsed`, `activeSidebarId`,
`setLayout(layout)`, `toggleLayout()`, `setCollapsed(bool)`, `toggleSidebar()`,
`showSidebar(id)`, `openPalette()` and `toggleDrawer()`.

## Text and translation

Pass `labels` to override any UI text (unknown keys raise, so typos are
caught). `NavBuddy2.Labels.defaults/0` lists every key.

```heex
<NavBuddy2.Nav.nav
  sidebars={MyAppWeb.Navigation.sidebars()}
  current_path={@current_path}
  labels={%{search: gettext("Search"), skip_to_content: gettext("Skip to content")}}
>
```

## Reference

### Attributes

| Attribute | Type | Default | Description |
|---|---|---|---|
| `sidebars` | list | required | `NavBuddy2.Sidebar` structs |
| `current_user` | any | `nil` | Passed to the permission resolver |
| `current_path` | string | `nil` | Current path, from `NavBuddy2.Hooks` or `@conn.request_path` |
| `layout` | string | `"sidebar"` | Default layout: `"sidebar"` or `"horizontal"` |
| `collapsed` | boolean | `false` | Default collapsed state of the detail panel |
| `active_sidebar_id` | any | page's sidebar | Sidebar shown in the panel on load |
| `searchable` | boolean | `true` | Filter input in the detail panel |
| `command_palette` | boolean | `true` | Cmd/Ctrl+K palette and the search button |
| `layout_switcher` | boolean | `true` | Layout toggle in the top bar |
| `rail` | `true`, `false`, `:auto` | `:auto` | Icon rail; `:auto` shows it with two or more sidebars |
| `labels` | map | `%{}` | Text overrides, see `NavBuddy2.Labels` |
| `id` | string | `"nav-buddy2-root"` | Root DOM id; prefix of every generated id |
| `csp_nonce` | string | `nil` | Nonce for the inline preference script |
| `class` | string | `""` | Classes for the root element |
| `main_class` | string | `""` | Classes for `<main>` |
| `sidebar_class` | string | `""` | Classes for the detail panel |
| `rail_class` | string | `""` | Classes for the icon rail |
| `horizontal_class` | string | `""` | Classes for the top bar |

### Slots

| Slot | Shown in |
|---|---|
| `inner_block` | `<main>`, rendered once |
| `brand` | Rail, top bar and drawer (rendered in several places, so avoid ids inside) |
| `header_actions` | Top bar, before the search button |
| `user_menu` | Right end of the top bar |
| `sidebar_footer` | Bottom of the detail panel |

### Navigation structs

- `NavBuddy2.Sidebar`: `id`, `title`, `icon`, `sections`, `position` (`:top` or `:bottom`), `permission`.
  A sidebar with a single link and no children becomes a direct link in the rail.
- `NavBuddy2.Section`: `title` (optional), `items`, `permission`.
- `NavBuddy2.Item`: `label`, `icon`, `to`, `exact`, `children`, `badge`,
  `badge_class`, `target`, `method`, `open_by_default`, `permission`.
  An item without `to` is a group: its row toggles its children.

Matching rules:

- Only the link to the page itself is the current page (`aria-current="page"`).
  On `/settings/profile`, "Profile" is current; a "Settings" link to `/settings`
  is highlighted and its group opens, but it is not current.
- Links match their own path and the pages below it, or only their own path
  with `exact: true`. Trailing slashes, query strings and fragments are ignored,
  so `/reports?tab=a` and `/reports?tab=b` both match `/reports`.
- Action links (`method: :delete` and other non-GET methods) never match: they
  are not pages.
- On a page below an entry that is not itself in the navigation (for example
  `/projects/42` under `/projects`), the entry is highlighted, nothing is marked
  current, and the last breadcrumb links back up to it.

## Upgrading from 0.3

See the [CHANGELOG](CHANGELOG.md) for the full list. In short:

- Remove `handle_event("nav_buddy2:switch_sidebar", ...)` from your LiveViews
  and add `NavBuddy2.Hooks` to your `live_session`.
- Remove `@alpinejs/persist` and `@alpinejs/collapse`; import the plugin from
  `"nav_buddy2"` and pass `dom: liveSocketDom()` to the LiveSocket.
- Add `@import "nav_buddy2";` to `app.css` and drop any `hero-*` safelist or
  `@source` line for the library.
- Remove the wrapping `<main>` from the nav's content and the `icon_renderer`
  config if it only rendered Heroicons.

## Architecture

```
Navigation definition (structs)
        |
Permission filter (once per render)
        |
NavBuddy2.Nav: rail, detail panel, top bar, drawer, palette
        |
Client: Alpine store (layout, collapsed, active sidebar) + CSS layout switching
```

## License

MIT
