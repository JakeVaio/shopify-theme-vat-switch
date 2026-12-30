import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { describe, it } from "node:test";
import { JSDOM } from "jsdom";

const script = readFileSync(new URL("../theme/assets/vat-switch.js", import.meta.url), "utf8");
const SWITCH = `<vat-switch><button role="switch" aria-checked="true"><span>VAT</span></button></vat-switch>`;

function page({ mode = "inc", body = SWITCH } = {}) {
  const { window } = new JSDOM(`<!doctype html><html data-vat="${mode}"><body>${body}</body></html>`, {
    url: "https://shop.test/",
    runScripts: "outside-only",
  });
  window.eval(script);
  const { document } = window;
  return {
    window,
    document,
    mode: () => document.documentElement.dataset.vat,
    states: () => [...document.querySelectorAll("button")].map((button) => button.getAttribute("aria-checked")),
  };
}

describe("the switch", () => {
  it("changes the page, remembers the choice and tells the theme", () => {
    const { window, document, mode, states } = page();
    const events = [];
    document.addEventListener("vat:change", (event) => events.push(event.detail.mode));
    document.querySelector("button span").click();
    assert.equal(mode(), "ex");
    assert.deepEqual(states(), ["false"]);
    assert.equal(window.localStorage.getItem("vat-mode"), "ex");
    document.querySelector("button").click();
    assert.equal(mode(), "inc");
    assert.deepEqual(events, ["ex", "inc"]);
  });

  it("starts in step with the page, and keeps several switches in step", () => {
    const { document, states } = page({ mode: "ex", body: SWITCH + SWITCH });
    assert.deepEqual(states(), ["false", "false"]);
    document.querySelector("button").click();
    assert.deepEqual(states(), ["true", "true"]);
  });

  it("works after the theme redraws the header", () => {
    const { document, mode, states } = page({ mode: "ex" });
    document.body.innerHTML = SWITCH;
    assert.deepEqual(states(), ["false"]);
    document.querySelector("button").click();
    assert.equal(mode(), "inc");
  });

  it("follows other tabs, and ignores junk", () => {
    const { window, mode } = page();
    const change = (key, newValue) => window.dispatchEvent(new window.StorageEvent("storage", { key, newValue }));
    change("vat-mode", "ex");
    assert.equal(mode(), "ex");
    change("vat-mode", "junk");
    change("other", "inc");
    assert.equal(mode(), "ex");
  });

  it("still works when storage is blocked", () => {
    const { window, document, mode } = page();
    window.Storage.prototype.setItem = () => {
      throw new Error("blocked");
    };
    document.querySelector("button").click();
    assert.equal(mode(), "ex");
  });

  it("can be loaded twice", () => {
    const { window } = page();
    assert.doesNotThrow(() => window.eval(script));
  });
});

it("split matches exact fractions", () => {
  const { split } = page().window.VatSwitch;
  for (const [rate, scaled] of [[0, 0n], [5, 50000n], [17.5, 175000n], [20, 200000n]]) {
    for (let cents = 0; cents < 100_000; cents += 13) {
      const divisor = 1000000n + scaled;
      const ex = Number((BigInt(cents) * 2000000n + divisor) / (2n * divisor));
      assert.deepEqual({ ...split(cents, rate) }, { inc: cents, ex, vat: cents - ex });
    }
  }
  assert.deepEqual({ ...split(1000, 20, false) }, { inc: 1200, ex: 1000, vat: 200 });
});
