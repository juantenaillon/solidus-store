# frozen_string_literal: true

require "solidus_storefront_spec_helper"

RSpec.describe "Home page (shop by need)", type: :system do
  def taxon(taxonomy_name, name)
    taxonomy = Spree::Taxonomy.find_by(name: taxonomy_name) || create(:taxonomy, name: taxonomy_name)
    create(:taxon, name: name, taxonomy: taxonomy, parent: taxonomy.root)
  end

  def product_in(*taxons, name:, price: 25, variants: [])
    create(:product_in_stock, name: name, price: price, taxons: taxons).tap do |product|
      create(:image, viewable: product.master)
      variants.each { |v| v.update!(product: product) }
    end
  end

  let(:sleepy) { taxon("Moods", "Sleepy") }
  let(:chill) { taxon("Moods", "Chill") }
  let(:gummies) { taxon("Categories", "Gummies") }
  let(:flower) { taxon("Categories", "Flower") }
  let(:bestseller) { taxon("Highlights", "Bestseller") }
  let(:bundle) { taxon("Highlights", "Bundle") }

  before do
    create(:store)
    product_in(sleepy, gummies, bestseller, name: "Sleep Gummies", price: 39)
    product_in(chill, flower, bestseller, name: "Chill Flower", variants: [ create(:variant) ])
    product_in(gummies, bundle, name: "Gummy Bundle")
    product_in(gummies, name: "Not Highlighted")
  end

  it "leads with the need tiles, in mood.com's order and wording" do
    visit root_path

    expect(page).to have_css("h1", text: "Weed for every need.")
    tiles = all("[aria-labelledby=shop-by-need] li a").map(&:text)
    expect(tiles).to eq([ "Better Sleep", "Chill Out" ])
    click_link "Better Sleep"
    expect(page).to have_current_path(nested_taxons_path(sleepy.permalink))
  end

  it "fills mood tiles with lifestyle photos, sized for phones and desktops" do
    product_in(taxon("Moods", "Focused"), gummies, name: "Focus Gummies")
    visit root_path

    tiles = all("[aria-labelledby=shop-by-need] li a").to_h { |a| [ a.text.squish, a ] }
    expect(tiles.keys).to eq([ "Better Sleep", "Chill Out", "Stay Focused" ])

    sleep_photo = tiles["Better Sleep"].find("img", visible: :all)
    expect(tiles["Better Sleep"]["data-need-tile"]).to eq("photo")
    expect(sleep_photo[:src]).to include("moods/sleepy-960")
    expect(sleep_photo[:srcset]).to match(%r{moods/sleepy-480.*480w, .*moods/sleepy-960.*960w})
    expect(sleep_photo[:sizes]).to be_present

    # No built-in photo for this mood: keeps the product image tile.
    expect(tiles["Stay Focused"]["data-need-tile"]).to eq("product")
  end

  it "prefers a photo uploaded on the mood in the admin" do
    sleepy.icon.attach(io: File.open(Spree::Core::Engine.root.join("lib/spree/testing_support/fixtures/blank.jpg")), filename: "sleep.jpg")
    visit root_path

    photo = find("[aria-labelledby=shop-by-need] a", text: "Better Sleep").find("img", visible: :all)
    expect(photo[:src]).to include("/rails/active_storage/representations/")
    expect(photo[:srcset].scan("/rails/active_storage/representations/").size).to eq(2)
  end

  it "lists product formats by how many products they have" do
    visit root_path

    expect(all("[aria-labelledby=explore-products] li").map(&:text).map(&:strip)).to eq([ "Gummies", "Flower" ])
  end

  it "shows bestsellers and bundles, and adds a single-variant product straight to the cart" do
    visit root_path

    within("#bestsellers") do
      expect(page).to have_content("Sleep Gummies")
      expect(page).to have_content("Chill Flower")
      expect(page).not_to have_content("Not Highlighted")
      expect(page).to have_link("Choose options") # Chill Flower has variants
    end
    within("#bundles") { expect(page).to have_content("Gummy Bundle") }

    within("#bestsellers li", text: "Sleep Gummies") { click_button "Add To Cart" }
    expect(page).to have_content("Shopping Cart")
    expect(page).to have_content("Sleep Gummies")
  end

  it "keeps the header nav short: shop all, top formats, bundles" do
    visit root_path

    within("header nav") do
      expect(page).to have_link("Shop All", href: products_path)
      expect(page).to have_link("Gummies")
      expect(page).to have_link("Bundles")
      expect(page).not_to have_link("Sleepy")
    end
  end
end
