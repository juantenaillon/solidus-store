# frozen_string_literal: true

require "solidus_storefront_spec_helper"

RSpec.describe "Products page grouped by type", type: :system do
  def taxon(taxonomy_name, name)
    taxonomy = Spree::Taxonomy.find_by(name: taxonomy_name) || create(:taxonomy, name: taxonomy_name)
    create(:taxon, name: name, taxonomy: taxonomy, parent: taxonomy.root)
  end

  let(:gummies) { taxon("Categories", "Gummies") }
  let(:flower) { taxon("Categories", "Flower") }
  let(:cookies) { taxon("Categories", "Cookies") }
  let(:sleepy) { taxon("Moods", "Sleepy") }
  let(:chill) { taxon("Moods", "Chill") }
  let(:bestseller) { taxon("Highlights", "Bestseller") }

  def section_titles
    all("[data-type-section] h2").map { |h| h.text.delete("›").squish }
  end

  def names_in(slug)
    within("[data-type-section='#{slug}']") { all("ul.products-grid li a").map(&:text).reject(&:blank?) }
  end

  before do
    create(:store)
    create(:product, name: "Sleep Gummies", price: 30, taxons: [ gummies, sleepy, bestseller ])
    create(:product, name: "Chill Gummies", price: 20, taxons: [ gummies, chill ])
    create(:product, name: "Night Flower", price: 40, taxons: [ flower, sleepy ])
    create(:product, name: "Oat Cookie", price: 10, taxons: [ cookies, chill ])
  end

  it "shows one titled section per type with a product count, in mood.com order" do
    visit products_path

    expect(section_titles).to eq([ "Gummies (2)", "Flower (1)", "Edibles (1)" ])
    expect(names_in("gummies")).to contain_exactly("Sleep Gummies", "Chill Gummies")
    expect(names_in("edibles")).to eq([ "Oat Cookie" ])
  end

  it "offers Type and Mood filters, and no merchandising tags" do
    visit products_path

    within(".taxonomies") do
      expect(all("[data-filter^='type-']").map { |a| a.text.squish }).to eq(%w[Gummies Flower Edibles])
      expect(all("[data-filter^='mood-']").map { |a| a.text.squish }).to contain_exactly("Sleepy", "Chill")
      expect(page).not_to have_link("Bestseller")
    end
  end

  it "filters by type, by mood, and both together" do
    visit products_path
    within(".taxonomies") { click_link "Gummies" }
    expect(section_titles).to eq([ "Gummies (2)" ])

    within(".taxonomies") { click_link "Sleepy" }
    expect(section_titles).to eq([ "Gummies (1)" ])
    expect(names_in("gummies")).to eq([ "Sleep Gummies" ])

    within(".taxonomies") { click_link "Gummies" } # untick: all types, still Sleepy
    expect(section_titles).to eq([ "Gummies (1)", "Flower (1)" ])

    within(".taxonomies") { click_link "Clear filters" }
    expect(section_titles).to eq([ "Gummies (2)", "Flower (1)", "Edibles (1)" ])
  end

  it "treats several choices in one group as any of them" do
    visit products_path(type: "gummies,edibles")
    expect(section_titles).to eq([ "Gummies (2)", "Edibles (1)" ])
  end

  it "keeps the Type and Mood choices when filtering by price" do
    visit products_path(type: "gummies")
    check "Price_Range__15.00_-__18.00" if page.has_field?("Price_Range__15.00_-__18.00")
    within("#sidebar_products_search") { click_button "Search" }

    expect(page).to have_current_path(/type=gummies/)
    expect(section_titles.map { |t| t.split(" (").first }.uniq).to all(eq("Gummies"))
  end

  it "groups search results by type too" do
    visit products_path(keywords: "ie") # Gummies, Cookie
    expect(section_titles).to eq([ "Gummies (2)", "Edibles (1)" ])
  end

  it "says when nothing matches and offers to clear the filters" do
    visit products_path(type: "flower", mood: "chill")
    expect(page).to have_content("No products found")
    expect(page).to have_link("Clear filters")
  end
  it "links each section title to that type's own page, shown as a grid" do
    visit products_path
    find("[data-type-link='gummies']").click

    expect(page).to have_current_path(products_path(type: "gummies"))
    expect(section_titles).to eq([ "Gummies (2)" ])
    expect(page).to have_css("[data-type-section='gummies'] ul.products-grid.grid")
    expect(page).not_to have_css("[data-type-link]")

    click_link "All products"
    expect(section_titles).to eq([ "Gummies (2)", "Flower (1)", "Edibles (1)" ])
  end

  it "gives each mood its own page, with the filters folded on landing" do
    visit nested_taxons_path(sleepy.permalink, keywords: "gummies")

    expect(page).to have_current_path(products_path(keywords: "gummies", mood: "sleepy"))
    expect(page).to have_css("h1[data-mood-title]", text: "Sleepy")
    expect(page).to have_title("Sleepy products")
    expect(find("#product-filters")["data-filters-toggle-active-value"]).to eq("0")
    # Folded on phones before the first paint, so nothing jumps when the page's JavaScript loads
    expect(page).to have_css("#product-filters > script", visible: :all, text: "open = false")
    click_link "‹ All products"
    expect(page).to have_current_path(products_path(keywords: "gummies"))
  end

  it "unfolds the filters once the shopper combines them" do
    visit products_path(mood: "sleepy,chill")
    expect(find("#product-filters")["data-filters-toggle-active-value"]).to eq("2")
    expect(page).to have_no_css("#product-filters > script", visible: :all)
    expect(page).to have_no_css("[data-mood-title]")

    visit products_path(mood: "sleepy", type: "gummies")
    expect(find("#product-filters")["data-filters-toggle-active-value"]).to eq("1")
  end

  it "keeps the mood filter on the See all link" do
    visit products_path(mood: "sleepy")
    within("[data-type-section='flower']") { click_link "See all" }

    expect(page).to have_current_path(products_path(mood: "sleepy", type: "flower"))
    expect(names_in("flower")).to eq([ "Night Flower" ])
  end

  it "shows the moods, potency and rating on each card" do
    product = Spree::Product.find_by(name: "Sleep Gummies")
    potency = create(:property, name: "Potency")
    rating = create(:property, name: "Rating")
    product.product_properties.create!(property: potency, value: "Medium")
    product.product_properties.create!(property: rating, value: "4.6 (1507 reviews)")

    visit products_path

    within("#product_#{product.id}") do
      expect(find("[data-card-moods]").text.squish).to eq("Sleepy")
      expect(find("[data-card-potency]").text.squish).to eq("Potency: Mid")
      expect(find("[data-card-potency]")["data-card-potency"]).to eq("2")
      expect(find("[data-card-rating]").text.squish).to end_with("4.6 (1.5k)")
      expect(find("[data-card-rating] [data-stars]")["data-stars"]).to eq("4.5")
    end
  end
end
