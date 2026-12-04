# frozen_string_literal: true

require "solidus_storefront_spec_helper"

# Product listings load what every card shows (images, moods, potency, rating)
# for the whole page at once. A card that looks anything up on its own makes
# the page's query count grow with the number of products: with ~160 products
# the /products page once ran ~690 queries on a cold cache.
RSpec.describe "Product listing queries", type: :request do
  def taxon(taxonomy_name, name)
    taxonomy = Spree::Taxonomy.find_by(name: taxonomy_name) || create(:taxonomy, name: taxonomy_name)
    Spree::Taxon.find_by(name: name, taxonomy: taxonomy) || create(:taxon, name: name, taxonomy: taxonomy, parent: taxonomy.root)
  end

  def queries_for
    count = 0
    counter = ->(*, payload) { count += 1 unless payload[:name] == "SCHEMA" || payload[:cached] }
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { yield }
    count
  end

  def add_products(count, offset: 0)
    count.times do |i|
      product = create(:product_in_stock, name: "Product #{offset + i}",
                                          taxons: [ taxon("Categories", "Gummies"), taxon("Moods", %w[Sleepy Chill][i % 2]) ])
      create(:image, viewable: product.master)
      product.set_property("Potency", "Medium")
      product.set_property("Rating", "4.5 (#{100 + i} reviews)")
    end
  end

  # No fragment cache: every card renders, as on the first visit after a deploy.
  around do |example|
    original = Rails.cache
    Rails.cache = ActiveSupport::Cache::NullStore.new
    example.run
  ensure
    Rails.cache = original
  end

  before do
    create(:store)
    add_products(3)
  end

  {
    "the products page" => "/products",
    "a mood page" => "/products?mood=sleepy",
    "a category page" => "/t/categories/gummies"
  }.each do |page, path|
    it "doesn't grow the query count with more products on #{page}" do
      get path
      expect(response).to have_http_status(:ok)
      before = queries_for { get path }

      add_products(6, offset: 3)
      after = queries_for { get path }

      expect(response.body.scan('class="product-card ').size).to be >= 4
      expect(after).to be <= before + 2
    end
  end
end
