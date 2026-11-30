# frozen_string_literal: true

require "solidus_storefront_spec_helper"

RSpec.describe Mood::MatrixifyImporter do
  let(:path) { file_fixture("matrixify_products.csv") }
  let(:fetched) { [] }
  let(:image_fetcher) do
    lambda do |url, _filename|
      fetched << url
      raise "image host not allowed" unless URI(url).host == "cdn.shopify.com"

      File.open(Rails.root.join("public/icon.png"))
    end
  end

  def import(**options)
    described_class.new(path, image_fetcher: image_fetcher, **options).call
  end

  before { create(:stock_location) }

  it "imports only active, visible products" do
    result = import

    expect(Spree::Product.pluck(:slug)).to contain_exactly("test-gummies", "test-tee", "test-bundle")
    expect(result.products_created).to eq(3)
    expect(result.products_skipped).to eq(2) # draft + hide-from-site
  end

  it "maps a product with options to variants with prices, stock and option values" do
    import
    product = Spree::Product.find_by!(slug: "test-gummies")

    expect(product.name).to eq("Test Sleep Gummies")
    expect(product.price).to eq(19.99)
    expect(product.meta_title).to eq("Sleep Gummies | Mood")
    expect(product.option_types.map(&:presentation)).to eq([ "Count" ])

    ten, thirty = product.variants.order(:position).to_a
    expect([ ten.sku, ten.price, ten.total_on_hand ]).to eq([ "GUM-TEST-10CT", 19.99, 25 ])
    expect([ thirty.sku, thirty.price, thirty.total_on_hand ]).to eq([ "GUM-TEST-30CT", 49, 0 ]) # -3 becomes 0
    expect(thirty.option_values.map(&:presentation)).to eq([ "30" ])
  end

  it "keeps single-variant products on the master variant" do
    import
    tee = Spree::Product.find_by!(slug: "test-tee")

    expect(tee.variants).to be_empty
    expect([ tee.master.sku, tee.price, tee.master.total_on_hand ]).to eq([ "MER-TEE", 25, 3 ])
  end

  it "cleans the description HTML" do
    import
    description = Spree::Product.find_by!(slug: "test-gummies").description

    expect(description).to eq("<p>Tasty <strong>sleep</strong> gummies.</p>alert(1)")
  end

  it "files products under categories, moods and highlights" do
    import
    taxons = Spree::Product.find_by!(slug: "test-gummies").taxons.map { |t| [ t.taxonomy.name, t.name ] }

    expect(taxons).to contain_exactly([ "Categories", "Gummies" ], [ "Moods", "Sleepy" ], [ "Moods", "Chill" ],
                                      [ "Highlights", "Bestseller" ])
    expect(Spree::Taxonomy.order(:position).first.name).to eq("Categories")
  end

  it "stores Mood details as product properties" do
    import
    product = Spree::Product.find_by!(slug: "test-gummies")

    expect(product.property("Potency")).to eq("Medium")
    expect(product.property("Compound")).to eq("THC, CBN")
    expect(product.property("Feeling")).to eq("Calm drift")
    expect(product.property("Rating")).to eq("4.6 (120 reviews)")
  end

  it "never stores internal cost columns" do
    import

    expect(Spree::Variant.where.not(cost_price: nil).pluck(:cost_price)).to all(be_nil)
  end

  it "attaches images in order and skips other hosts" do
    result = import
    gummies = Spree::Product.find_by!(slug: "test-gummies")

    expect(gummies.images.map { |i| i.attachment.filename.to_s }).to eq([ "gummies-front.png", "gummies-back.png" ])
    expect(gummies.images.first.alt).to eq("Gummies front")
    expect(result.images).to eq(3)
    expect(result.warnings).to include(a_string_matching(/test-bundle: image x.png skipped/))
  end

  it "renames a SKU that another product already uses" do
    result = import

    expect(Spree::Product.find_by!(slug: "test-bundle").master.sku).to eq("GUM-TEST-10CT-test-bundle")
    expect(result.warnings).to include(a_string_matching(/SKU GUM-TEST-10CT is used by another product/))
  end

  it "updates instead of duplicating when run twice" do
    import
    second = import

    expect(Spree::Product.count).to eq(3)
    expect(Spree::Variant.count).to eq(5) # 3 masters + 2 gummy variants
    expect(Spree::Image.count).to eq(3)
    expect(second.products_created).to eq(0)
    expect(second.products_updated).to eq(3)
    expect(second.images).to eq(0)
  end

  it "removes other products and empty categories only when asked" do
    old = create(:product, name: "Solidus T-Shirt", taxons: [ create(:taxon, name: "Clothing") ])

    import
    expect(old.reload).not_to be_discarded

    result = import(remove_missing: true)
    expect(old.reload).to be_discarded
    expect(result.products_removed).to eq(1)
    expect(Spree::Taxon.where(name: "Clothing")).to be_empty
  end

  describe "importing in parts" do
    # The fixture has 3 importable products: test-gummies, test-tee, test-bundle.
    it "imports only that part's slice of the importable products" do
      first = import(part: 1, parts: 2)
      expect(Spree::Product.pluck(:slug)).to contain_exactly("test-gummies", "test-tee")
      expect(first.products_skipped).to eq(2)

      import(part: 2, parts: 2)
      expect(Spree::Product.pluck(:slug)).to contain_exactly("test-gummies", "test-tee", "test-bundle")
    end

    it "adds up to the same catalog as one whole-file import" do
      (1..4).each { |part| import(part: part, parts: 4) }

      expect(Spree::Product.count).to eq(3)
      expect(Spree::Variant.count).to eq(5)
      expect(Spree::Image.count).to eq(3)
    end

    it "refuses to remove missing products when importing one part" do
      expect { import(part: 1, parts: 4, remove_missing: true) }.to raise_error(ArgumentError, /whole file/)
    end
  end

  it "only downloads images from Shopify's CDN" do
    importer = described_class.new(path)

    expect { importer.send(:download_image, "https://evil.example.com/x.png", "x.png") }
      .to raise_error(/not allowed/)
    expect { importer.send(:download_image, "http://cdn.shopify.com/x.png", "x.png") }
      .to raise_error(/not allowed/)
  end
end
