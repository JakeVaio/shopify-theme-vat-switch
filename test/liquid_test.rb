# Renders the snippets with Liquid, the engine Shopify themes run on.
require "json"
require "liquid"
require "minitest/autorun"

THEME = File.expand_path("../theme", __dir__)

class Snippets
  def read_template_file(name) = File.read("#{THEME}/snippets/#{name}.liquid")
end

module ShopifyFilters
  def money(cents) = format("£%.2f", cents.to_i / 100.0)
  def money_with_currency(cents) = "#{money(cents)} GBP"
  def asset_url(name) = "/assets/#{name}"
  def stylesheet_tag(url) = %(<link rel="stylesheet" href="#{url}">)
end

class LiquidTest < Minitest::Test
  def render(source, settings: {}, country: "GB", taxes_included: true, cart: {}, **variables)
    environment = Liquid::Environment.build do |env|
      env.file_system = Snippets.new
      env.register_filter(ShopifyFilters)
      env.error_mode = :strict
    end
    template = Liquid::Template.parse(source, environment: environment)
    globals = {
      "settings" => settings.transform_keys(&:to_s),
      "localization" => { "country" => { "iso_code" => country } },
      "cart" => { "taxes_included" => taxes_included, "items" => [] }.merge(cart.transform_keys(&:to_s)),
    }
    context = Liquid::Context.build(
      environment: environment, static_environments: globals, outer_scope: variables.transform_keys(&:to_s), rethrow_errors: true
    )
    template.render!(context)
  end

  def text(html) = html.gsub(/<[^>]+>/, " ").gsub(/\s+/, " ").strip
  def shown(html, mode) = html.scan(%r{<(\w+) class="[^"]*vat-#{mode}">(.*?)</\1>}m).map { |match| text(match[1]) }

  def price(cents, args = "", **options)
    html = render("{% render 'vat-price', cents: cents, show_label: false#{args} %}", cents: cents, **options)
    %w[inc ex].map { |mode| html[%r{<span class="vat-#{mode}">(.*?)</span>}m, 1]&.strip }
  end

  def product(metafield: nil, gift_card: false)
    { "gift_card?" => gift_card, "metafields" => { "custom" => { "vat_rate" => { "value" => metafield } } } }
  end

  def test_shows_both_prices_with_labels
    html = render("{% render 'vat-price', cents: 12000 %}")
    assert_equal "£120.00 inc. VAT £100.00 ex. VAT", text(html)
  end

  def test_matches_exact_fractions
    [0, 5, 17.5, 20, 21, 8.875].each do |rate|
      (0..3000).step(7).each do |cents|
        inc, ex = price(cents, settings: { vat_rate: rate })
        exact = (Rational(cents) / (1 + rate.to_r / 100)).round(half: :up)
        assert_equal [cents, exact].map { |value| format("£%.2f", value / 100.0) }, [inc, ex], "#{cents} at #{rate}%"
      end
    end
  end

  def test_adds_vat_when_store_prices_exclude_it
    assert_equal ["£12.00", "£10.00"], price(1000, taxes_included: false)
    assert_equal ["£11.74", "£9.99"], price(999, taxes_included: false, settings: { vat_rate: 17.5 })
  end

  def test_product_rates
    assert_equal ["£12.00", "£12.00"], price(1200, ", product: product", product: product(metafield: 0))
    assert_equal ["£10.50", "£10.00"], price(1050, ", product: product", product: product(metafield: 5))
    assert_equal ["£12.00", "£10.00"], price(1200, ", product: product", product: product)
    assert_equal ["£12.00", "£12.00"], price(1200, ", product: product", product: product(gift_card: true))
    assert_equal ["£12.00", "£12.00"], price(1200, ", product: product, rate: 0", product: product(metafield: 5))
  end

  def test_other_countries_see_the_plain_price
    settings = { vat_countries: "gb, im" }
    assert_equal "£12.00", render("{% render 'vat-price', cents: 1200 %}", settings: settings, country: "US")
    assert_equal ["£12.00", "£10.00"], price(1200, settings: settings, country: "IM")
    assert_equal "", render("{% render 'vat-switch' %}{% render 'vat-cart-total' %}", country: "US").strip
    refute_includes render("{% render 'vat-head' %}", country: "US"), "<script"
  end

  def test_currency_code_follows_the_theme
    assert_includes render("{% render 'vat-price', cents: 1200 %}", settings: { currency_code_enabled: true }), "£10.00 GBP"
    html = render("{% render 'vat-price', cents: 1200, with_currency: false %}", settings: { currency_code_enabled: true })
    refute_includes html, "GBP"
  end

  def test_one_price_as_plain_text
    html = render("{% render 'vat-price', cents: 1200, only: 'inc' %}|{% render 'vat-price', cents: 1200, only: 'ex' %}")
    assert_equal "£12.00|£10.00", html
  end

  def test_labels_are_escaped
    html = render("{% render 'vat-price', cents: 1200 %}{% render 'vat-switch' %}",
      settings: { vat_label_inc: "<b>", vat_label_ex: "<b>", vat_switch_label: "<b>" })
    refute_includes html, "<b>"
  end

  def cart_rows(items, total, **options)
    lines = items.map { |cents, rate| { "final_line_price" => cents, "product" => product(metafield: rate) } }
    html = render("{% render 'vat-cart-total' %}", cart: { items: lines, total_price: total }, **options)
    pence = ->(row) { row[/£([\d.]+)/, 1].delete(".").to_i }
    { html: html, ex: shown(html, "ex").map(&pence), inc: shown(html, "inc").map(&pence) }
  end

  def test_cart_rows
    assert_equal [[10000, 2000], [2000]], cart_rows([[12000, nil]], 12000).values_at(:ex, :inc)
    assert_equal [22000, 2000], cart_rows([[12000, nil], [12000, 0]], 24000)[:ex]
  end

  def test_cart_shares_an_order_discount
    assert_equal [8000, 1600], cart_rows([[12000, nil]], 9600)[:ex]
    assert_equal [19800, 1800], cart_rows([[12000, nil], [12000, 0]], 21600)[:ex]
  end

  def test_cart_rows_always_add_up
    random = Random.new(42)
    300.times do
      items = Array.new(random.rand(1..6)) { [random.rand(1..50_000), [nil, 0, 5, 17.5].sample(random: random)] }
      total = [items.sum(&:first) - random.rand(0..500), 0].max
      rows = cart_rows(items, total)
      assert_equal total, rows[:ex].sum
      assert_equal rows[:ex].last, rows[:inc].first
    end
  end

  def test_cart_when_prices_exclude_vat
    rows = cart_rows([[10000, nil]], 9000, taxes_included: false)
    assert_equal "Subtotal ex. VAT £90.00 VAT, added at checkout £18.00", text(rows[:html])
  end

  def test_empty_cart_shows_nothing
    assert_equal "", cart_rows([], 0)[:html].strip
  end

  def test_head_uses_the_default_setting
    assert_includes render("{% render 'vat-head' %}"), ": 'inc';"
    assert_includes render("{% render 'vat-head' %}", settings: { vat_default: "ex" }), ": 'ex';"
  end

  def test_settings_are_valid
    ids = JSON.parse(File.read("#{THEME}/settings.json"))["settings"].map { |setting| setting["id"] }
    used = Dir["#{THEME}/**/*.liquid"].flat_map { |file| File.read(file).scan(/settings\.(vat_\w+)/).flatten }.uniq
    assert_equal used.sort, ids.sort
  end
end
