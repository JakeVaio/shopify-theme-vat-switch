import assert from "node:assert/strict";
import { cpSync, mkdtempSync, mkdirSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import { it } from "node:test";
import { themeCheckRun } from "@shopify/theme-check-node";

// Runs Shopify's own theme linter on the files, set out as they are in a theme.
it("passes Shopify's Theme Check", async () => {
  const theme = mkdtempSync(join(tmpdir(), "theme-"));
  try {
    cpSync(fileURLToPath(new URL("../theme", import.meta.url)), theme, { recursive: true });
    mkdirSync(join(theme, "layout"));
    mkdirSync(join(theme, "locales"));
    writeFileSync(join(theme, "locales/en.default.json"), "{}");
    writeFileSync(
      join(theme, "layout/theme.liquid"),
      `<!doctype html>
<html lang="en">
  <head>
    <title>{{ page_title }}</title>
    {{ content_for_header }}
    {% render 'vat-head' %}
  </head>
  <body>
    {% render 'vat-switch', label: 'VAT', class: 'x' %}
    {% render 'vat-price', cents: product.price, product: product, rate: 20, with_currency: true, show_label: true, only: 'inc' %}
    {% render 'vat-cart-total' %}
    {{ content_for_layout }}
  </body>
</html>
`,
    );
    const { offenses } = await themeCheckRun(theme);
    const found = offenses.map(({ check, uri, message }) => `${check} in ${uri.split("/").at(-1)}: ${message}`);
    assert.deepEqual(found, []);
  } finally {
    rmSync(theme, { recursive: true });
  }
});
