# Changelog

All notable changes to NavBuddy2 will be documented in this file.

## [0.4.0] - 2026-12-06

A rewrite of the rendering layer: content renders once, layouts switch with
CSS, UI state lives on the client, and every renderer is accessible.

### Breaking changes

- **No more `nav_buddy2:switch_sidebar` event.** Switching sidebars happens on
  the client. Remove the `handle_event` clause from your LiveViews.
- **New `NavBuddy2.Hooks` on_mount hook** keeps `@current_path` up to date. Add
  it to your `live_session`.
- **JavaScript:** import from `"nav_buddy2"` and pass `dom: liveSocketDom()` to
  the LiveSocket. `@alpinejs/persist` and `@alpinejs/collapse` are no longer
  used. The `$navBuddy2` magic, `x-nav-persist` and `NavBuddy2Hook` are removed.
- **CSS:** add `@import "nav_buddy2";` to `app.css`. It registers the library's
  templates with Tailwind, so remove hand-written `hero-*` safelists and
  `@source` lines for the library.
- **The nav renders `<main>`** around its content (with a skip link). Remove any
  `<main>` you wrapped the content in.
- **Permissions with a `nil` user:** when no resolver is configured, gated
  elements are now shown to everyone (previously hidden for a `nil` user
  only). With a resolver, a `nil` user still sees no gated element.
- **`collapsed` defaults to `false`** (the detail panel starts expanded).
- **Renderer modules are internal.** Render through `NavBuddy2.Nav.nav/1`; the
  renderers' attributes changed and they no longer filter permissions.
- **Layout preferences** are stored under `nav_buddy2_preferences` and saved
  only when the user changes them. The old `nav_buddy2_layout` key is migrated
  once.
- Removed the empty `NavBuddy2.Application` module.

### Added

- Breadcrumbs in the top bar, built from the tree (`NavBuddy2.Active.breadcrumbs/2`).
- Children at any depth, in every renderer and the command palette.
- Slots: `brand`, `header_actions`, `user_menu`, `sidebar_footer`.
- Attributes: `layout_switcher`, `rail`, `labels`, `id`, `csp_nonce`, `main_class`.
- `NavBuddy2.Labels` for translating every piece of UI text.
- Icons as strings (`"hero-folder"`) or atoms, with no configuration needed
  for Heroicons; `icon_renderer` is optional. `NavBuddy2.Icon.classes/1`
  lists the icons a tree uses.
- `NavBuddy2.Active.find_active/2`, which picks the most specific match.
- Accessibility: `aria-current` on the current page, disclosure buttons with
  `aria-expanded`/`aria-controls`, a focus-trapped drawer and palette, a
  combobox palette with `aria-activedescendant`, a skip link, labelled
  icon-only buttons and reduced-motion support.
- `package.json`, so the JavaScript and CSS resolve as `"nav_buddy2"`.
- Tests for every renderer, the nav component and a router-mounted LiveView,
  and CI against the lowest and latest supported LiveView.

### Fixed

- Page content was rendered up to five times (once per layout) and kept stale
  copies after switching layout.
- Pressing Enter in the command palette crashed the LiveView on LiveView 1.x.
- A non-exact root link (`to: "/"`) was active on every page.
- A parent link was marked `aria-current="page"` on its children's pages (for
  example "Archived" on `/projects/archived/2025`), so several links claimed to
  be the current page. Only the link to the page itself is current now
  (`NavBuddy2.Active.current?/2`); parents stay highlighted and open. On a page
  below an entry that is not in the navigation, nothing is marked current and
  the last breadcrumb links up to that entry. Action links (`method: :delete`)
  and empty targets such as `"#"` never match, and the icon rail marks the
  sidebar shown in the panel with `aria-pressed` instead of `aria-current`.
- Labels containing quotes broke Alpine expressions in the filter and palette.
- Items with both a link and children could not be expanded.
- Mobile drawer groups at the same position in different sections opened together.
- After a live patch into a closed submenu (for example a `patch` link from
  `/projects/archived` to `/projects/archived/2025`), the submenu could stay
  closed with the current page hidden inside it, depending on the Alpine
  version. Submenus now follow the server when the current page moves into or
  out of them, and keep the user's own open or closed choice otherwise.
- Duplicate DOM ids across renderers.
- The layout toggle flashed the default layout on every page load.
- The permission filter ran several times per render.
- Upgraded Phoenix and plug_crypto in the lock to versions without known advisories.

## [0.3.0] - 2026-02-24

### ✨ Added

- **Collapsible sidebar** — Sidebar defaults to collapsed, showing only the icon rail. Collapsed state persists in localStorage.
- **Sticky page header** — New header bar above main content showing breadcrumb navigation (sidebar title → page title) with glassmorphism styling (`bg-base-100/80 backdrop-blur`).
- **Header sidebar toggle** — Rotating chevron arrow in the page header to expand/collapse the sidebar. Replaces the old hamburger button on the icon rail.
- **Command palette in header** — Search icon (🔍) on the right side of the page header that opens the command palette (`⌘K`), consistent with the horizontal layout.
- **Intelligent icon rail behavior** — Simple sidebars (single navigable item) link directly on click. Multi-item sidebars show a flyout menu on click when collapsed, or switch the active sidebar when expanded.
- **Flyout menus** — Fixed-position flyout panels for multi-item sidebars in collapsed mode. Uses daisyUI `menu` component for consistent theming. Bottom-positioned items anchor upward to stay within the viewport.

### 🔄 Changed

- **Sidebar width** — Reduced from `w-72` (288px) to `w-60` (240px) for a tighter layout.
- **Sidebar slide animation** — Slide in/out transition uses full `translateX` for a more dramatic effect (300ms in, 200ms out).
- **Page header z-index** — Increased to `z-30` to stay above scrollable content.
- **Icon rail buttons** — Switched from `transition-all` to `transition-colors` to avoid conflicts with the wiggle animation.
- **Flyout styling** — Uses daisyUI `menu bg-base-200 rounded-box shadow-lg` matching dropdown conventions. Active items use `bg-primary/10 text-primary font-medium`.
- **Desktop layout container** — Added `overflow-x-hidden` to prevent horizontal scrollbar from sidebar slide animation.

### 🗑️ Removed

- **Hamburger toggle on icon rail** — Replaced by the header chevron arrow for better discoverability.
- **Sidebar close arrow** — Removed the redundant chevron_left button from the sidebar header, since the page header arrow is the sole toggle.

### 🐛 Fixed

- **Command palette trigger** — Uses `window.dispatchEvent(new CustomEvent(...))` instead of Alpine `$dispatch()` to correctly reach the `.window` listener.
- **Bottom flyout positioning** — Flyouts for bottom-positioned sidebar items now anchor upward using measured panel height via `$nextTick`.
- **Active state in flyouts** — Uses explicit `bg-primary/10 text-primary` classes matching the sidebar, instead of daisyUI's generic `active` class which applies neutral colors.
