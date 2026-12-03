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
    # The empty rating row still holds its place so titles line up.
    expect(html.css("section.dark\\:text-black > p.h-4")).to be_present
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

  it "offers a 280px and a 400px image so the browser picks one for the screen" do
    product = create(:product, name: "Pictured")
    create(:image, viewable: product.master)
    img = render_inline(described_class.new(product, price: build(:price))).at_css("img")

    sources = img[:srcset].split(", ").map { |source| source.split(" ") }
    expect(sources.map(&:last)).to eq(%w[280w 400w])
    sizes = sources.map { |url, _| ActiveStorage::Variation.decode(url.split("/")[-2]).transformations[:resize_to_limit] }
    expect(sizes).to eq([ [ 280, 280 ], [ 400, 400 ] ])
    expect(img[:sizes]).to eq(ProductCardComponent::IMAGE_SIZES)
  end

  it "has no srcset without an image" do
    html = render_inline(described_class.new(build(:product, id: 125), price: build(:price)))
    expect(html.css("img[srcset]")).to be_empty
  end

  it "puts the potency on the image and the rating above the title" do
    product = create(:product, name: "Rated")
    product.product_properties.create!(property: create(:property, name: "Potency"), value: "High")
    product.product_properties.create!(property: create(:property, name: "Rating"), value: "4.0 (12 reviews)")
    html = render_inline(described_class.new(product, price: build(:price)))

    expect(html.at_css(".product-card_image [data-card-potency]").text.squish).to end_with("Strong")
    expect(html.at_css("[data-card-rating] [data-stars]")["data-stars"]).to eq("4")
    expect(html.to_html.index("data-card-rating")).to be < html.to_html.index("product-card_header")
  end

  it "shows whole stars plus a green half star for any fraction" do
    stars = ->(value) { Nokogiri::HTML(ApplicationController.render(partial: "products/reviews/stars", locals: { value: value, halves: true })).at_css("[data-stars]")["data-stars"] }

    expect([ 4.0, 4.1, 4.9, 1.0, 5.0 ].map(&stars)).to eq(%w[4 4.5 4.5 1 5])
  end

  it "shortens large review counts" do
    component = described_class.new(build(:product), price: build(:price))
    expect([ component.short_count(980), component.short_count(1000), component.short_count(4567) ]).to eq(%w[980 1k 4.6k])
  end
end
