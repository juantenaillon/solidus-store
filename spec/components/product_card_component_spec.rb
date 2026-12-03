# frozen_string_literal: true

require "solidus_storefront_spec_helper"

RSpec.describe ProductCardComponent, type: :component do
  include FactoryBot::Syntax::Methods

  it "renders the product with its main image and price" do
    product = build(:product, name: "The best product", id: 123)
    price = build(:price)
    rendered_component = render_inline(described_class.new(product, price: price))

    aggregate_failures do
      expect(rendered_component.css("li .product-card_header a").to_html).to include("The best product")
      expect(rendered_component.css("li .product-card_header a").first[:href]).to eq("/products/123")
      expect(rendered_component.css("li .product-card_image a").first[:href]).to eq("/products/123")
    end
  end

  it "leaves out moods, potency and rating when the product has none" do
    product = build(:product, name: "Plain", id: 124)
    html = render_inline(described_class.new(product, price: build(:price)))

    expect(html.css("[data-card-moods], [data-card-potency], [data-card-rating]")).to be_empty
    expect(html.css("li").first[:class]).to include("w-full")
  end

  it "lazy-loads the image unless the card is in the first screenful" do
    product = create(:product, name: "Pictured")
    create(:image, viewable: product.master)

    lazy = render_inline(described_class.new(product, price: build(:price))).at_css("img")
    expect(lazy.to_h).to include("loading" => "lazy", "width" => "400", "height" => "400", "decoding" => "async")
    expect(lazy["fetchpriority"]).to be_nil

    first = render_inline(described_class.new(product, price: build(:price), priority: true)).at_css("img")
    expect(first.to_h).to include("loading" => "eager", "fetchpriority" => "high")
  end

  it "shortens large review counts" do
    component = described_class.new(build(:product), price: build(:price))
    expect([ component.short_count(980), component.short_count(1000), component.short_count(4567) ]).to eq(%w[980 1k 4.6k])
  end
end
