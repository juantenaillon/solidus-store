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
    expect(page).to have_current_path(products_path(mood: "sleepy"))
  end

  it "fills mood tiles with lifestyle photos, sized for phones and desktops" do
    product_in(taxon("Moods", "Focused"), gummies, name: "Focus Gummies")
    visit root_path

    tiles = all("[aria-labelledby=shop-by-need] li a").to_h { |a| [ a.text.squish, a ] }
    expect(tiles.keys).to eq([ "Better Sleep", "Chill Out", "Stay Focused" ])

    sleep_photo = tiles["Better Sleep"].find("img", visible: :all)
    expect(tiles["Better Sleep"]["data-need-tile"]).to eq("photo")
    expect(sleep_photo[:src]).to include("moods/sleepy-960")
    expect(sleep_photo[:srcset]).to match(%r{moods/sleepy-360.*360w, .*moods/sleepy-480.*480w, .*moods/sleepy-960.*960w})
    # Every tile fits on a phone's first screen, so none waits to scroll in.
    expect(all("[data-need-tile] img", visible: :all).map { |img| img[:loading] }.uniq).to eq([ nil ])
    expect(sleep_photo[:sizes]).to be_present
    expect(sleep_photo[:style]).to eq("object-position: 30% 25%") # keeps the face in the crop

    # No built-in photo for this mood: keeps the product image tile.
    expect(tiles["Stay Focused"]["data-need-tile"]).to eq("product")
  end

  it "prefers a photo uploaded on the mood in the admin" do
    sleepy.icon.attach(io: File.open(Spree::Core::Engine.root.join("lib/spree/testing_support/fixtures/blank.jpg")), filename: "sleep.jpg")
    visit root_path

    photo = find("[aria-labelledby=shop-by-need] a", text: "Better Sleep").find("img", visible: :all)
    expect(photo[:src]).to include("/rails/active_storage/representations/")
    expect(photo[:srcset].scan("/rails/active_storage/representations/").size).to eq(3)
    expect(photo[:style]).to eq("object-position: 50% 20%")
  end

  it "lists product formats in Mood's order, with Treat and Candies as one Treats tile" do
    product_in(taxon("Categories", "Candies"), name: "Sour Candy")
    product_in(taxon("Categories", "Treat"), name: "Choc Treat")
    product_in(taxon("Categories", "Tincture"), name: "Drops") # not one of the homepage formats
    3.times { |i| product_in(flower, name: "More Flower #{i}") } # count no longer decides the order
    visit root_path

    expect(all("[aria-labelledby=explore-products] li").map { |li| li.text.squish }).to eq([ "Gummies", "Flower", "Treats" ])
    expect(find("[data-format-tile=treats]")[:href]).to eq(products_path(type: "edibles"))
    expect(find("[data-format-tile=gummies]")[:href]).to eq(nested_taxons_path(gummies.permalink))
    within("header nav") { expect(page).to have_link("Treats", href: products_path(type: "edibles")) }

    find("[data-format-tile=treats]").click
    expect(page).to have_content("Sour Candy")
    expect(page).to have_content("Choc Treat")
  end

  it "shows bestsellers and bundles as swipeable rows of product cards" do
    visit root_path

    within("#bestsellers") do
      expect(page).to have_css("h2", text: "Bestsellers")
      expect(page).not_to have_css("h2", text: "(")
      expect(all("ul.products-grid li .product-card_header").map { |h| h.text.squish }).to contain_exactly("Sleep Gummies", "Chill Flower")
      expect(page).to have_css("[data-card-moods]", text: "Sleepy")
    end
    within("#bundles") { expect(page).to have_content("Gummy Bundle") }

    within("#bestsellers") { click_link "See all" }
    expect(page).to have_current_path(nested_taxons_path(bestseller.permalink))
    expect(page).to have_content("Sleep Gummies")
  end

  it "links the bestsellers row to all products when nothing is marked bestseller" do
    Spree::Classification.where(taxon: bestseller).delete_all
    visit root_path

    within("#bestsellers") { expect(page).to have_link("See all", href: products_path) }
  end

  it "gives each product format its own colourful tile" do
    visit root_path

    tiles = all("[data-format-tile]")
    expect(tiles.map { |t| t["data-format-tile"] }).to eq(%w[gummies flower])
    expect(tiles.map { |t| t[:class][/bg-[a-z]+/] }.uniq.size).to eq(2)
    expect(tiles.first).to have_css("img", visible: :all)
  end

  it "shows the publications Mood was featured in, right after the mood tiles" do
    visit root_path

    within("[data-press]") do
      expect(page).to have_css("h2", text: "Featured in")
      expect(all("svg[role=img]").map { |logo| logo["aria-label"] }).to eq([ "Forbes", "VICE", "Inc.", "Benzinga", "HuffPost" ])
    end
    sections = all("main section").map { |section| section["aria-labelledby"] }
    expect(sections.index("featured-in")).to eq(sections.index("shop-by-need") + 1)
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
