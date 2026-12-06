// Run with: node --test assets/test/nav_buddy2.test.js (or npm test)
import { test, describe, beforeEach, afterEach } from "node:test";
import assert from "node:assert/strict";

import { followServerOpenState, liveSocketDom } from "../nav_buddy2.js";

// Minimal stand-ins for DOM elements: only what the code under test reads.
function el(attrs = {}, scope) {
  return {
    attrs,
    getAttribute(name) {
      return Object.prototype.hasOwnProperty.call(attrs, name) ? attrs[name] : null;
    },
    ...(scope ? { _x_dataStack: [scope, { open: "parent scope, must not change" }] } : {}),
  };
}

describe("followServerOpenState", () => {
  test("opens a group when the server opens it (the current page moved inside)", () => {
    const scope = { open: false };
    const changed = followServerOpenState(
      el({ "data-nb2-open": "false" }, scope),
      el({ "data-nb2-open": "true" })
    );

    assert.equal(changed, true);
    assert.equal(scope.open, true);
  });

  test("closes a group when the server closes it (the current page moved out)", () => {
    const scope = { open: true };
    followServerOpenState(el({ "data-nb2-open": "true" }, scope), el({ "data-nb2-open": "false" }));
    assert.equal(scope.open, false);
  });

  test("keeps the user's choice while the server state does not change", () => {
    // Server says closed both times; the user opened the group by hand.
    const opened = { open: true };
    assert.equal(
      followServerOpenState(el({ "data-nb2-open": "false" }, opened), el({ "data-nb2-open": "false" })),
      false
    );
    assert.equal(opened.open, true);

    // Server says open both times; the user closed the group by hand.
    const closed = { open: false };
    followServerOpenState(el({ "data-nb2-open": "true" }, closed), el({ "data-nb2-open": "true" }));
    assert.equal(closed.open, false);
  });

  test("changes only the element's own scope", () => {
    const from = el({ "data-nb2-open": "false" }, { open: false });
    followServerOpenState(from, el({ "data-nb2-open": "true" }));
    assert.equal(from._x_dataStack[1].open, "parent scope, must not change");
  });

  test("ignores elements that are not disclosure groups", () => {
    const scope = { open: false };
    assert.equal(followServerOpenState(el({}, scope), el({ "data-nb2-open": "true" })), false);
    assert.equal(followServerOpenState(el({ "data-nb2-open": "false" }, scope), el({})), false);
    assert.equal(
      followServerOpenState(el({ "data-nb2-open": "false" }, { other: 1 }), el({ "data-nb2-open": "true" })),
      false
    );
    assert.equal(followServerOpenState(el({ "data-nb2-open": "false" }), el({ "data-nb2-open": "true" })), false);
    assert.equal(scope.open, false);
  });
});

describe("liveSocketDom", () => {
  let clones;

  beforeEach(() => {
    clones = [];
    globalThis.window = {
      Alpine: {
        clone(from, to) {
          // Record the state Alpine copies onto the incoming element.
          clones.push({ from, to, open: from._x_dataStack[0].open });
        },
      },
    };
  });

  afterEach(() => {
    delete globalThis.window;
  });

  test("follows the server state before Alpine copies the state across", () => {
    const from = el({ "data-nb2-open": "false" }, { open: false });
    const to = el({ "data-nb2-open": "true" });

    liveSocketDom().onBeforeElUpdated(from, to);

    assert.equal(clones.length, 1);
    assert.equal(clones[0].to, to);
    assert.equal(clones[0].open, true, "the incoming element must be rendered as open");
  });

  test("leaves elements without Alpine state alone", () => {
    liveSocketDom().onBeforeElUpdated(el({ "data-nb2-open": "false" }), el({ "data-nb2-open": "true" }));
    assert.equal(clones.length, 0);
  });

  test("does nothing when Alpine is not on window", () => {
    delete globalThis.window;
    globalThis.window = {};
    const scope = { open: false };

    assert.doesNotThrow(() =>
      liveSocketDom().onBeforeElUpdated(el({ "data-nb2-open": "false" }, scope), el({ "data-nb2-open": "true" }))
    );
    assert.equal(scope.open, false);
  });

  test("composes with the app's own dom callbacks", () => {
    const seen = [];
    const onBeforeElAdded = () => "added";
    const dom = liveSocketDom({
      onBeforeElAdded,
      onBeforeElUpdated(from, to) {
        seen.push([from, to]);
        return "from app";
      },
    });

    const from = el({}, { open: false });
    const to = el({});

    assert.equal(dom.onBeforeElUpdated(from, to), "from app");
    assert.deepEqual(seen, [[from, to]]);
    assert.equal(clones.length, 1);
    assert.equal(dom.onBeforeElAdded, onBeforeElAdded);
  });
});
