# frozen_string_literal: true

require "solidus_storefront_spec_helper"

RSpec.describe "Homepage performance", type: :request do
  def taxon(taxonomy_name, name)
    taxonomy = Spree::Taxonomy.find_by(name: taxonomy_name) || create(:taxonomy, name: taxonomy_name)
    create(:taxon, name: name, taxonomy: taxonomy, parent: taxonomy.root)
  end

  def queries_for
    count = 0
    counter = ->(*, payload) { count += 1 unless payload[:name] == "SCHEMA" || payload[:cached] }
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { yield }
    count
  end

  around do |example|
    original = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    example.run
  ensure
    Rails.cache = original
  end

  before do
    create(:store)
    moods = %w[Sleepy Chill Happy].map { |m| taxon("Moods", m) }
    formats = %w[Gummies Flower Pre-Rolls Drinks].map { |c| taxon("Categories", c) }
    bestseller = taxon("Highlights", "Bestseller")
    bundle = taxon("Highlights", "Bundle")
    12.times do |i|
      product = create(:product_in_stock, name: "Product #{i}",
                                          taxons: [ moods[i % 3], formats[i % 4], (i.even? ? bestseller : bundle) ])
      create(:image, viewable: product.master)
      product.set_property("Rating", "4.5 (#{100 + i} reviews)")
    end
  end

  it "serves a repeat visit from cache in a small, fixed number of queries" do
    get root_path # fills the cache
    expect(response).to have_http_status(:ok)

    expect(queries_for { get root_path }).to be <= 35
  end

  it "doesn't grow the query count with more products" do
    get root_path
    before = queries_for { get root_path }

    4.times { |i| create(:product_in_stock, name: "Extra #{i}") }
    get root_path
    expect(queries_for { get root_path }).to be <= before + 2
  end

  it "shows catalog changes straight away (the cache key follows the catalog)" do
    get root_path
    expect(response.body).not_to include("Brand New Gummies")

    product = create(:product_in_stock, name: "Brand New Gummies",
                                        taxons: [ Spree::Taxon.find_by!(name: "Bestseller") ])
    create(:image, viewable: product.master)

    get root_path
    expect(response.body).to include("Brand New Gummies")
  end
end
