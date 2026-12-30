# shopify-theme-vat-switch

A switch that shows every price in your Shopify theme with or without VAT. It is a few files you add to your theme, so there is no app and no monthly fee.

![The same shop with VAT on and off. Every price changes and the total to pay stays the same.](docs/vat-switch.png)

## Which one do I need?

| Your store | Use |
| --- | --- |
| Runs on a **Shopify theme**, such as Dawn or Horizon, or one from the Theme Store. You edit it under Online Store, Themes | **This one** |
| Is a **headless** site built with React, such as Next.js or Hydrogen. It has its own code and hosting | [vat-switch](https://github.com/JakeVaio/vat-switch) |

Not sure? If you change how your shop looks with **Customize** in the Shopify admin, you have a theme and this is the right one. In code, a theme has a `layout/theme.liquid` file.

## What it does

- **Shopify works out both prices.** Nothing guesses prices from the page, so it keeps working when a basket or variant updates.
- **No flash of the wrong price.** A returning visitor's choice is applied before the page is drawn.
- **The basket adds up.** Subtotal plus VAT is always exactly the total, including with discounts and mixed VAT rates.
- **Zero and reduced rates** for each product, through a metafield. Gift cards have no VAT.
- **Only where it applies.** Visitors from other countries see normal prices and no switch.
- **Settings in the theme editor** for the rate, countries and labels.

## Install with your coding agent

You need a copy of your theme on your computer. [Shopify CLI](https://shopify.dev/docs/api/shopify-cli) gets one with `shopify theme pull`. Open that folder in Claude Code, Cursor, Codex or similar, and paste this:

```text
Add a VAT switch to this Shopify theme, using the files from
https://github.com/JakeVaio/shopify-theme-vat-switch

1. Check this is a Shopify theme: layout/theme.liquid must exist. If it does
   not, and there is a package.json that uses React, stop and tell me to use
   https://github.com/JakeVaio/vat-switch instead.
2. Clone that repository into a temporary folder outside the theme. Read its
   README.md and the notes at the top of each file in theme/snippets.
3. Copy theme/assets, theme/snippets and theme/sections into this theme. If a
   file with the same name is already here, stop and ask me.
4. Add the object in theme/settings.json to the end of the list in
   config/settings_schema.json. Do not copy it over as a file.
5. Put {% render 'vat-head' %} just before </head> in layout/theme.liquid.
6. Put {% render 'vat-switch' %} in the header, and in the mobile menu if
   the header hides it on small screens.
7. Search every .liquid file for the money filters: money,
   money_with_currency, money_without_trailing_zeros. For each price a shopper
   sees, use the vat-price snippet and pass the product, so that its own VAT
   rate applies:
     {% render 'vat-price', cents: product.price, product: product %}
     {% render 'vat-price', cents: item.final_line_price, product: item.product %}
   - If the theme saves a formatted price in a variable first, wrap the
     snippet in capture.
   - The t filter escapes HTML unless the translation key ends in _html. For
     those sentences and for attributes, use the snippet's "only" option.
   - Use show_label: false for crossed-out prices and basket lines.
8. Put {% render 'vat-cart-total' %} just above the total on the basket page
   and in the basket drawer. Do not change the total itself.
9. Do not change structured data, meta tags, gift card balances, price filters,
   order pages, emails or data attributes that scripts read.
10. Look for prices drawn by JavaScript, such as Intl.NumberFormat or a
    formatMoney function. Use VatSwitch.split from assets/vat-switch.js there,
    with elements that have the classes vat-inc and vat-ex.
11. Run shopify theme check and fix anything new. Then run shopify theme dev,
    flip the switch, and check the home page, a collection, a product with
    variants, search, the basket page and the basket drawer. Change a variant
    and a quantity with the switch off. The total to pay must never change.
12. Do not push to my live theme. Tell me how to push this as a new
    unpublished theme, so I can look at it first.

Finish by listing the files you changed, any prices you left alone and why,
and the settings I should check in the theme editor.
```

## Install by hand

Work on a copy: in the Shopify admin, duplicate your theme first.

1. Copy the files in [`theme/assets`](theme/assets), [`theme/snippets`](theme/snippets) and [`theme/sections`](theme/sections) into the same folders in your theme.
2. Add the contents of [`theme/settings.json`](theme/settings.json) to the end of the list in `config/settings_schema.json`, with a comma before it.
3. In `layout/theme.liquid`, add this just before `</head>`:

   ```liquid
   {% render 'vat-head' %}
   ```

4. Add the switch. Either put `{% render 'vat-switch' %}` in your header, or open the theme editor and add the **VAT switch** section to the header.
5. Wherever the theme shows a price, swap it:

   ```liquid
   {{ product.price | money }}
   ```

   becomes

   ```liquid
   {% render 'vat-price', cents: product.price, product: product %}
   ```

6. Just above the total in your basket, add:

   ```liquid
   {% render 'vat-cart-total' %}
   ```

In Dawn, step 5 means `snippets/price.liquid`, `sections/main-cart-items.liquid` and `snippets/cart-drawer.liquid`, and step 6 means `sections/main-cart-footer.liquid` and `snippets/cart-drawer.liquid`.

## Settings

These appear in the theme editor under **Theme settings, VAT switch**.

| Setting | Default | |
| --- | --- | --- |
| VAT rate | 20 | |
| Countries | GB | Codes such as `GB, IM`. Everyone else sees normal prices |
| New visitors see prices | Including VAT | |
| Labels | English | The switch, "inc. VAT" and "ex. VAT". For words in the basket, edit `vat-cart-total.liquid` |

### Products with another VAT rate

Create a product metafield with the namespace and key `custom.vat_rate`, of type **Decimal**. Set it to `0` for zero-rated products or `5` for reduced-rate ones. Products without it use the rate in the settings.

### `vat-price` options

| Option | |
| --- | --- |
| `cents` | The price, as Liquid gives it |
| `product` | The product, so its own VAT rate is used |
| `rate` | A VAT rate that overrides everything else |
| `show_label` | `false` hides "inc. VAT" and "ex. VAT" |
| `with_currency` | Shows the currency code. Follows your theme's setting if you leave it out |
| `only` | `'inc'` or `'ex'` gives that one price as plain text |

To show anything else in just one mode, give it the class `vat-inc` or `vat-ex`. To recolour the switch, set `--vat-switch-on` and `--vat-switch-off` in your CSS.

### For scripts

`window.VatSwitch` has `getMode()`, `setMode('ex')` and `split(cents, rate)`. The document sends a `vat:change` event when the choice changes.

## Good to know

- It works whether or not your Shopify prices include tax. It reads your store's tax setting.
- It changes what shoppers see in your theme. Checkout, order emails and invoices are Shopify's own and stay as they are.
- Prices that other apps draw, such as reviews or bundle widgets, will not change.
- In the UK, prices shown to consumers must include VAT. Keep the default if you sell to the public as well as to trade.

## Tests

```bash
bundle install && ruby test/liquid_test.rb
npm install && npm test
```

The snippets are rendered with Shopify's open-source Liquid engine, and the files are checked with Theme Check, Shopify's theme linter. They have also been added to Dawn 16.2 and checked there.

## Licence

MIT
