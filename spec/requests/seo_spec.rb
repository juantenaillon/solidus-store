# frozen_string_literal: true

require "solidus_storefront_spec_helper"

RSpec.describe "Search and AI-agent tags", type: :request do
  let(:store) { create(:store, name: "Mood") }
  let(:categories) { create(:taxonomy, name: "Categories") }
  let(:gummies) { create(:taxon, name: "Gummies", taxonomy: categories, parent: categories.root) }
  let(:product) do
    create(:product_in_stock, name: "Sleepy Gummies", price: 29, sku: "SLEEPY-1",
           description: "Fall asleep faster &amp; wake up rested.", taxons: [ gummies ])
  end

  before { store }

  def doc = Nokogiri::HTML(response.body)
  def meta(name) = doc.at_css("meta[name='#{name}'], meta[property='#{name}']")&.[]("content")
  def json_ld = doc.css("script[type='application/ld+json']").map { |s| JSON.parse(s.text) }

  it "describes the homepage, with organization and site-search structured data" do
    get "/"

    expect(doc.at_css("title").text).to eq("Weed for every need - Mood")
    expect(meta("description")).to start_with("Shop gummies, flower, pre-rolls")
    expect(meta("og:type")).to eq("website")
    expect(meta("og:image")).to match(%r{\Ahttp://www.example.com/assets/quiz-bundle-1792-\h+\.jpg\z})
    expect(meta("twitter:card")).to eq("summary_large_image")
    expect(meta("robots")).to be_nil

    graph = json_ld.first.fetch("@graph")
    expect(graph.map { |node| node["@type"] }).to eq(%w[Organization WebSite])
    expect(graph.last.dig("potentialAction", "target")).to eq("http://www.example.com/products?keywords={search_term_string}")
  end

  it "gives product pages Product structured data with price, stock and rating" do
    create(:image, viewable: product.master)
    Mood::Review.create!(product: product, user: create(:user), rating: 4, title: "Good",
                         body: "Slept well all night", approved_at: Time.current)

    get "/products/#{product.slug}"

    expect(meta("og:type")).to eq("product")
    expect(meta("og:image")).to start_with("http://www.example.com/rails/active_storage/representations/proxy/")
    expect(meta("description")).to eq("Fall asleep faster & wake up rested.")

    data = json_ld.find { |d| d["@type"] == "Product" }
    expect(data).to include("name" => "Sleepy Gummies", "sku" => "SLEEPY-1",
                            "url" => "http://www.example.com/products/#{product.slug}",
                            "description" => "Fall asleep faster & wake up rested.")
    expect(data["brand"]).to eq("@type" => "Brand", "name" => "Mood")
    expect(data["image"].first).to start_with("http://www.example.com/rails/active_storage/")
    expect(data["offers"]).to include("price" => "29.00", "priceCurrency" => "USD",
                                      "availability" => "https://schema.org/InStock")
    expect(data["aggregateRating"]).to include("ratingValue" => 4.0, "reviewCount" => 1, "bestRating" => 5)
  end

  it "leaves out the rating when there are no reviews" do
    get "/products/#{product.slug}"

    expect(json_ld.find { |d| d["@type"] == "Product" }).not_to have_key("aggregateRating")
  end

  it "reads stock from the variants when the product has sizes" do
    product = create(:product, name: "Gummy Sizes", price: 19)
    variant = create(:variant, product: product)
    variant.stock_items.first.set_count_on_hand(5)
    product.master.stock_items.each { |item| item.set_count_on_hand(0) }

    get "/products/#{product.slug}"

    offer = json_ld.find { |d| d["@type"] == "Product" }["offers"]
    expect(offer["availability"]).to eq("https://schema.org/InStock")
  end

  it "makes a single product type its own landing page" do
    product

    get "/products?type=gummies"

    expect(doc.at_css("title").text).to eq("Gummies - Mood")
    expect(meta("description")).to eq("Shop 1 Gummies products: compare potency, moods and reviews, and find the right fit. Free shipping over $99.")
    expect(doc.at_css("link[rel=canonical]")["href"]).to eq("http://www.example.com/products?type=gummies")
    expect(meta("robots")).to be_nil
  end

  it "keeps combinations of filters out of search results" do
    get "/products?type=gummies,flower"

    expect(meta("robots")).to eq("noindex, follow")
    expect(doc.at_css("link[rel=canonical]")["href"]).to eq("http://www.example.com/products")
  end

  it "keeps quiz results out of search results" do
    get "/quiz/results?goal=any&format=any&strength=any"

    expect(meta("robots")).to eq("noindex, follow")
  end

  it "uses a category's own description when it has one" do
    gummies.update!(description: "Chewy, precise doses.")

    get "/t/#{gummies.permalink}"

    expect(doc.at_css("title").text).to eq("Gummies - Mood")
    expect(meta("description")).to eq("Chewy, precise doses.")
  end

  context "on a non-production site (SEARCH_NOINDEX=true)" do
    before do
      allow(ENV).to receive(:[]).and_call_original
      allow(ENV).to receive(:[]).with("SEARCH_NOINDEX").and_return("true")
    end

    it "asks search engines not to index anything" do
      get "/"
      expect(meta("robots")).to eq("noindex, follow")
      expect(response.headers["X-Robots-Tag"]).to eq("noindex, nofollow")

      get "/robots.txt"
      expect(response.body).to include("User-agent: *\nDisallow: /")
      expect(response.headers["X-Robots-Tag"]).to eq("noindex, nofollow")
    end
  end
end
