# frozen_string_literal: true

require "solidus_storefront_spec_helper"

RSpec.describe "Template rendering", type: :system do
  after do
    Capybara.ignore_hidden_elements = true
  end

  let!(:taxon) {
    taxonomy = create :taxonomy, name: "Solidus Brand"
    create :taxon, name: "Accessories", taxonomy: taxonomy, parent: taxonomy.root
  }

  before do
    Capybara.ignore_hidden_elements = false

    Spree::Store.create!(
      code: "spree",
      name: "My Spree Store",
      url: "spreestore.example.com",
      mail_from_address: "test@example.com",
      default: true
    )
  end

  def canonical
    find("link[rel=canonical]")[:href]
  end

  def noindex?
    page.has_css?("meta[name=robots][content*=noindex]")
  end

  it "points the canonical tag at the site's own host, not the store record's placeholder URL" do
    visit root_path

    expect(URI(canonical).path).to eq("/")
    expect(canonical).not_to include("spreestore.example.com")
  end

  it "uses APP_HOST for the canonical URL in production" do
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with("APP_HOST").and_return("shop.example.com")

    visit root_path

    expect(canonical).to eq("https://shop.example.com/")
  end

  it "keeps keyword searches out of search results, pointing at the full listing" do
    create(:product_in_stock, name: "Solidus Mug", price: 10.00)

    visit products_path(keywords: "solidus")

    expect(page).to have_content("Solidus Mug")
    expect(URI(canonical).request_uri).to eq("/products")
    expect(noindex?).to be(true)
  end

  it "keeps price-filtered category pages out of search results" do
    create(:product_in_stock, name: "Solidus Mug", taxons: [ taxon ])

    visit nested_taxons_path(taxon)

    within "#sidebar_products_search" do
      check "Under $10.00"
      click_on "Search"
    end
    expect(page).to have_content "No products found"

    expect(URI(canonical).request_uri).to eq("/t/solidus-brand/accessories")
    expect(noindex?).to be(true)
  end

  it "gives later pages of a category their own canonical URL" do
    create(:product_in_stock, name: "Solidus Mug 1", taxons: [ taxon ])
    create(:product_in_stock, name: "Solidus Mug 2", taxons: [ taxon ])

    visit nested_taxons_path(taxon, per_page: 1, page: 2)

    expect(URI(canonical).request_uri).to eq("/t/solidus-brand/accessories?page=2")
    expect(noindex?).to be(false)
  end
end
