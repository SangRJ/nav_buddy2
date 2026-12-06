/**
 * NavBuddy2 Alpine.js plugin.
 *
 *   import Alpine from "alpinejs"
 *   import NavBuddy2, { liveSocketDom } from "nav_buddy2"
 *
 *   Alpine.plugin(NavBuddy2)
 *   window.Alpine = Alpine
 *   Alpine.start()
 *
 *   const liveSocket = new LiveSocket("/live", Socket, {
 *     params: { _csrf_token: csrfToken },
 *     dom: liveSocketDom()
 *   })
 *
 * Only `alpinejs` is required: no persist or collapse plugins.
 *
 * Provides:
 *   - $store.nav: layout, collapsed sidebar, active sidebar, current path.
 *     Layout and collapsed state persist in localStorage, but only once the
 *     user changes them, so server defaults apply until then.
 *   - x-nb2-trap: traps focus inside dialogs and restores it on close.
 *   - Alpine components used by the renderers: nb2Palette, nb2Flyout, nb2Filter.
 *   - liveSocketDom(): LiveSocket `dom` option that keeps Alpine state across
 *     LiveView patches.
 */

const STORAGE_KEY = "nav_buddy2_preferences";
// Written by @alpinejs/persist in nav_buddy2 <= 0.3; migrated once and removed.
const LEGACY_LAYOUT_KEY = "nav_buddy2_layout";

export const SOFT_SPRING_EASING = "cubic-bezier(0.25, 1.1, 0.4, 1)";

const FOCUSABLE =
  'a[href], button:not([disabled]), input:not([disabled]):not([type="hidden"]), select:not([disabled]), textarea:not([disabled]), [tabindex]:not([tabindex="-1"])';

// ---------------------------------------------------------------------------
// Preferences
// ---------------------------------------------------------------------------

function readPreferences() {
  try {
    const raw = localStorage.getItem(STORAGE_KEY);
    const prefs = raw ? JSON.parse(raw) : {};
    return prefs && typeof prefs === "object" ? prefs : {};
  } catch {
    return {};
  }
}

function writePreference(key, value) {
  try {
    const prefs = readPreferences();
    prefs[key] = value;
    localStorage.setItem(STORAGE_KEY, JSON.stringify(prefs));
  } catch {
    // localStorage unavailable (private mode, disabled storage): keep in memory only.
  }
}

function migrateLegacyLayout() {
  try {
    const raw = localStorage.getItem(LEGACY_LAYOUT_KEY);
    if (raw === null) return;
    localStorage.removeItem(LEGACY_LAYOUT_KEY);
    const layout = normalizeLayout(JSON.parse(raw));
    if (layout && readPreferences().layout === undefined) writePreference("layout", layout);
  } catch {
    // ignore malformed legacy values
  }
}

/** Maps a layout name to "sidebar" or "horizontal" ("auto" is an alias of "sidebar"). */
export function normalizeLayout(value) {
  if (value === "horizontal") return "horizontal";
  if (value === "sidebar" || value === "auto") return "sidebar";
  return null;
}

// ---------------------------------------------------------------------------
// Paths
// ---------------------------------------------------------------------------

/** Removes trailing slashes, a query string and a fragment. */
export function normalizePath(path) {
  if (!path) return "/";
  const bare = String(path).split(/[?#]/)[0];
  return bare.replace(/\/+$/, "") || "/";
}

/** Exact or prefix match, mirroring NavBuddy2.Active on the server. */
export function isPathActive(itemPath, currentPath, exact = false) {
  const current = normalizePath(currentPath);
  const item = normalizePath(itemPath);
  if (exact || item === "/") return current === item;
  return current === item || current.startsWith(item + "/");
}

// ---------------------------------------------------------------------------
// DOM helpers
// ---------------------------------------------------------------------------

function rootElement() {
  return document.querySelector("[data-nb2-root]");
}

function isMacPlatform() {
  const platform = navigator.userAgentData?.platform || navigator.platform || "";
  return /mac|iphone|ipad|ipod/i.test(platform);
}

function focusableIn(el) {
  return [...el.querySelectorAll(FOCUSABLE)].filter(
    (node) => !node.closest("[inert]") && node.getClientRects().length > 0
  );
}

/**
 * LiveSocket `dom` option that copies Alpine state onto incoming elements
 * before LiveView patches them, so Alpine-bound attributes and component
 * state survive server updates. Pass your own `dom` callbacks to compose.
 */
export function liveSocketDom(dom = {}) {
  return {
    ...dom,
    onBeforeElUpdated(from, to) {
      if (from._x_dataStack && window.Alpine) {
        followServerOpenState(from, to);
        window.Alpine.clone(from, to);
      }
      if (dom.onBeforeElUpdated) return dom.onBeforeElUpdated(from, to);
    },
  };
}

/**
 * Disclosure groups (children of an item) keep the user's open or closed
 * choice across LiveView patches, but follow the server when its open state
 * changes, i.e. when the current page moves into or out of the group (for
 * example after a live patch to a child page). The server state is in
 * `data-nb2-open`; the group's own Alpine scope holds `open`.
 *
 * Returns true when it changed the group's state.
 */
export function followServerOpenState(from, to) {
  const before = from.getAttribute("data-nb2-open");
  const after = to.getAttribute("data-nb2-open");
  // The element's own x-data scope is first in its stack (Alpine.clone relies on the same).
  const scope = from._x_dataStack && from._x_dataStack[0];

  if (before === null || after === null || before === after || !scope || !("open" in scope)) {
    return false;
  }

  scope.open = after === "true";
  return true;
}

// ---------------------------------------------------------------------------
// Plugin
// ---------------------------------------------------------------------------

export default function NavBuddy2Plugin(Alpine) {
  migrateLegacyLayout();

  Alpine.store("nav", {
    layout: "sidebar",
    sidebarCollapsed: false,
    activeSidebarId: null,
    currentPath: window.location.pathname,
    isMac: isMacPlatform(),

    init() {
      this.hydrate();
    },

    /** Reads server defaults from the root element; stored preferences win. */
    hydrate() {
      const root = rootElement();
      const data = root ? root.dataset : {};
      const prefs = readPreferences();

      this.layout = normalizeLayout(prefs.layout) || normalizeLayout(data.nb2Layout) || "sidebar";
      this.sidebarCollapsed =
        typeof prefs.sidebarCollapsed === "boolean"
          ? prefs.sidebarCollapsed
          : data.nb2Collapsed === "true";
      this.activeSidebarId = data.nb2ActiveSidebar || data.nb2DefaultSidebar || this.activeSidebarId;
      this.currentPath = window.location.pathname;
    },

    /** After a LiveView navigation: follow the page's sidebar when it has one. */
    syncFromPage() {
      this.currentPath = window.location.pathname;
      const data = rootElement()?.dataset;
      if (!data) return;
      if (data.nb2ActiveSidebar) {
        this.activeSidebarId = data.nb2ActiveSidebar;
      } else if (!document.querySelector(`[data-nb2-sidebar="${CSS.escape(this.activeSidebarId || "")}"]`)) {
        this.activeSidebarId = data.nb2DefaultSidebar || null;
      }
    },

    get shortcutLabel() {
      return this.isMac ? "⌘K" : "Ctrl K";
    },

    setLayout(layout) {
      const value = normalizeLayout(layout);
      if (!value) return;
      this.layout = value;
      writePreference("layout", value);
    },

    toggleLayout() {
      this.setLayout(this.layout === "horizontal" ? "sidebar" : "horizontal");
    },

    setCollapsed(collapsed) {
      this.sidebarCollapsed = Boolean(collapsed);
      writePreference("sidebarCollapsed", this.sidebarCollapsed);
    },

    toggleSidebar() {
      this.setCollapsed(!this.sidebarCollapsed);
    },

    /** Shows a sidebar's sections in the detail panel (client-side only). */
    showSidebar(id) {
      this.activeSidebarId = String(id);
    },

    isActive(path, exact = false) {
      return isPathActive(path, this.currentPath, exact);
    },

    isChildActive(paths) {
      return paths.some((path) => this.isActive(path));
    },

    openPalette() {
      window.dispatchEvent(new CustomEvent("nav-buddy2:open-command-palette"));
    },

    toggleDrawer() {
      window.dispatchEvent(new CustomEvent("nav-buddy2:toggle-mobile-drawer"));
    },
  });

  if (!window.__navBuddy2Listeners) {
    window.__navBuddy2Listeners = true;
    const store = () => Alpine.store("nav");

    // The nav may render after the plugin registers (e.g. app.js in <head>).
    document.addEventListener("DOMContentLoaded", () => store().hydrate());
    window.addEventListener("phx:page-loading-stop", () => store().syncFromPage());
    window.addEventListener("popstate", () => (store().currentPath = window.location.pathname));
  }

  // -------------------------------------------------------------------------
  // x-nb2-trap="expression": while truthy, keeps Tab focus inside the element,
  // focuses its [data-nb2-autofocus] (or first focusable) element, and restores focus
  // to the previously focused element when it turns falsy.
  // Modifier .noscroll also locks page scroll while active.
  // -------------------------------------------------------------------------
  Alpine.directive("nb2-trap", (el, { expression, modifiers }, { effect, evaluateLater, cleanup }) => {
    const evaluate = evaluateLater(expression);
    let active = false;
    let previous = null;
    let previousOverflow = "";

    const onKeydown = (event) => {
      if (event.key !== "Tab") return;
      const nodes = focusableIn(el);
      if (nodes.length === 0) return event.preventDefault();
      const first = nodes[0];
      const last = nodes[nodes.length - 1];
      if (event.shiftKey && document.activeElement === first) {
        event.preventDefault();
        last.focus();
      } else if (!event.shiftKey && document.activeElement === last) {
        event.preventDefault();
        first.focus();
      }
    };

    const activate = () => {
      active = true;
      previous = document.activeElement;
      el.addEventListener("keydown", onKeydown);
      if (modifiers.includes("noscroll")) {
        previousOverflow = document.documentElement.style.overflow;
        document.documentElement.style.overflow = "hidden";
      }
      // Wait for x-show to reveal the element before moving focus.
      requestAnimationFrame(() =>
        requestAnimationFrame(() => {
          if (!active) return;
          const target = el.querySelector("[data-nb2-autofocus]") || focusableIn(el)[0];
          target?.focus();
        })
      );
    };

    const deactivate = () => {
      active = false;
      el.removeEventListener("keydown", onKeydown);
      if (modifiers.includes("noscroll")) document.documentElement.style.overflow = previousOverflow;
      if (previous && document.contains(previous)) previous.focus();
      previous = null;
    };

    effect(() =>
      evaluate((value) => {
        if (value && !active) activate();
        else if (!value && active) deactivate();
      })
    );

    cleanup(() => active && deactivate());
  });

  // -------------------------------------------------------------------------
  // nb2Filter: filters server-rendered rows by their data-nb2-search text.
  //   <div x-data="nb2Filter"> <input x-model="search">
  //     <li data-nb2-search="..." x-show="matches($el.dataset.nb2Search)">
  // -------------------------------------------------------------------------
  Alpine.data("nb2Filter", () => ({
    search: "",
    get query() {
      return this.search.trim().toLowerCase();
    },
    get filtering() {
      return this.query !== "";
    },
    matches(text) {
      return this.query === "" || String(text || "").includes(this.query);
    },
  }));

  // -------------------------------------------------------------------------
  // nb2Flyout: a fixed-position panel next to an icon-rail button.
  //   x-ref="button" on the trigger, x-ref="panel" on the panel,
  //   x-bind:style="{ left: left + 'px', top: top + 'px' }" on the panel.
  // -------------------------------------------------------------------------
  Alpine.data("nb2Flyout", () => ({
    open: false,
    left: 0,
    top: 0,
    toggle() {
      this.open ? this.close() : this.show();
    },
    show() {
      this.open = true;
      this.$nextTick(() => this.position());
    },
    close(returnFocus = false) {
      if (!this.open) return;
      this.open = false;
      if (returnFocus) this.$refs.button?.focus();
    },
    position() {
      const button = this.$refs.button;
      const panel = this.$refs.panel;
      if (!button || !panel) return;
      const rail = button.closest("[data-nb2-rail]") || button;
      const railRect = rail.getBoundingClientRect();
      const rect = button.getBoundingClientRect();
      const height = panel.offsetHeight;
      const pad = 12;
      const preferUp = rect.top + rect.height / 2 > window.innerHeight / 2;
      let top = preferUp ? rect.bottom - height : rect.top;
      top = Math.max(pad, Math.min(top, window.innerHeight - height - pad));
      this.left = railRect.right + 8;
      this.top = top;
    },
  }));

  // -------------------------------------------------------------------------
  // nb2Palette: command palette over server-rendered options.
  // Options carry data-nb2-option, data-nb2-index (0..n-1) and
  // data-nb2-search. Selecting an option clicks its link, so LiveView's own
  // link handling navigates (live redirect, full load or new tab).
  // -------------------------------------------------------------------------
  Alpine.data("nb2Palette", () => ({
    open: false,
    query: "",
    active: 0,
    entries: [],

    init() {
      this.readEntries();
      this.$watch("query", () => (this.active = 0));
    },

    readEntries() {
      const list = this.$refs.list;
      this.entries = list
        ? [...list.querySelectorAll("[data-nb2-option]")].map((el) => ({
            index: Number(el.dataset.nb2Index),
            search: el.dataset.nb2Search || "",
          }))
        : [];
    },

    /** Indexes of the options matching the query, in display order. */
    get visible() {
      const q = this.query.trim().toLowerCase();
      return this.entries.filter((e) => q === "" || e.search.includes(q)).map((e) => e.index);
    },

    isVisible(index) {
      return this.visible.includes(index);
    },

    isSelected(index) {
      return this.visible[this.active] === index;
    },

    optionId(index) {
      return `${this.$root.id}-option-${index}`;
    },

    get activeDescendant() {
      const index = this.visible[this.active];
      return index === undefined ? null : this.optionId(index);
    },

    show() {
      this.readEntries();
      this.query = "";
      this.active = 0;
      this.open = true;
    },

    close() {
      this.open = false;
    },

    toggle() {
      this.open ? this.close() : this.show();
    },

    onShortcut(event) {
      if ((event.metaKey || event.ctrlKey) && !event.altKey && event.key?.toLowerCase() === "k") {
        event.preventDefault();
        this.toggle();
      }
    },

    move(delta) {
      const count = this.visible.length;
      if (count === 0) return;
      this.active = (this.active + delta + count) % count;
      this.$nextTick(() => document.getElementById(this.activeDescendant)?.scrollIntoView({ block: "nearest" }));
    },

    hover(index) {
      const position = this.visible.indexOf(index);
      if (position !== -1) this.active = position;
    },

    select() {
      const index = this.visible[this.active];
      if (index === undefined) return;
      const option = this.$refs.list.querySelector(`[data-nb2-index="${index}"]`);
      const link = option?.matches("a") ? option : option?.querySelector("a");
      this.close();
      link?.click();
    },
  }));
}
