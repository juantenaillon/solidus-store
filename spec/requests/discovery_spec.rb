# frozen_string_literal: true

require "solidus_storefront_spec_helper"

RSpec.describe "robots.txt, sitemap.xml and llms.txt", :age_gate, type: :request do
  let(:categories) { create(:taxonomy, name: "Categories") }
  let(:moods) { create(:taxonomy, name: "Moods") }
  let(:gummies) { create(:taxon, name: "Gummies", taxonomy: categories, parent: categories.root) }
  let(:sleepy) { create(:taxon, name: "Sleepy", taxonomy: moods, parent: moods.root) }
  let!(:product) do
    create(:product_in_stock, name: "Sleepy Gummies", price: 29, taxons: [ gummies, sleepy ],
           description: "<p>Fall asleep faster &amp; wake up rested.</p>")
  end

  before { create(:store, name: "Mood") }

  it "welcomes crawlers (past the age gate) and points them at the sitemap" do
    get "/robots.txt"

    expect(response).to have_http_status(:ok)
    expect(response.media_type).to eq("text/plain")
    expect(response.headers["Cache-Control"]).to include("public")
    expect(response.body).to include("User-agent: *\nAllow: /")
    expect(response.body).to include("Disallow: /checkout", "Disallow: /age-check", "Disallow: /*?*keywords=")
    expect(response.body).to include("User-agent: GPTBot", "User-agent: ClaudeBot", "User-agent: PerplexityBot")
    expect(response.body).to include("Sitemap: http://www.example.com/sitemap.xml")
    expect(response.headers["X-Robots-Tag"]).to be_nil
  end

  it "lists home, listings, the quiz, categories and products in the sitemap" do
    discontinued = create(:product, name: "Old Gummies", discontinue_on: 1.day.ago)

    get "/sitemap.xml"

    expect(response.media_type).to eq("application/xml")
    locs = Nokogiri::XML(response.body).remove_namespaces!.css("url loc").map(&:text)
    expect(locs).to include(
      "http://www.example.com/", "http://www.example.com/products",
      "http://www.example.com/products?type=gummies", "http://www.example.com/products?mood=sleepy",
      "http://www.example.com/quiz", "http://www.example.com/t/categories/gummies",
      "http://www.example.com/products/#{product.slug}"
    )
    expect(locs).not_to include("http://www.example.com/products/#{discontinued.slug}")
    # Mood category pages redirect to the filtered listing above
    expect(locs).not_to include("http://www.example.com/t/moods/sleepy")
    lastmod = Nokogiri::XML(response.body).remove_namespaces!
                      .at_xpath("//url[loc='http://www.example.com/products/#{product.slug}']/lastmod").text
    expect(lastmod).to eq(product.updated_at.to_date.iso8601)
  end

  it "summarises the catalog in Markdown for AI assistants" do
    get "/llms.txt"

    expect(response.media_type).to eq("text/markdown")
    expect(response.body).to start_with("# Mood\n")
    expect(response.body).to include("- [Gummies](http://www.example.com/products?type=gummies)")
    expect(response.body).to include("- [Better Sleep](http://www.example.com/products?mood=sleepy)")
    expect(response.body).to include("[Product quiz](http://www.example.com/quiz)")
    expect(response.body).to include(
      "- [Sleepy Gummies](http://www.example.com/products/#{product.slug}): $29.00 · Fall asleep faster & wake up rested."
    )
  end
end
