# frozen_string_literal: true

require "solidus_storefront_spec_helper"

RSpec.describe "products", type: :system, caching: true do
  let!(:taxon) { create(:taxon, taxonomy: create(:taxonomy)) }
  let!(:product) { create(:product, taxons: [ taxon ]) }
  let!(:product2) { create(:product, taxons: [ taxon ]) }

  before do
    # warm up the cache
    visit products_path

    clear_cache_events
  end

  it "reads from cache upon a second viewing" do
    visit products_path
    expect(cache_writes.count).to eq(0)
  end

  it "busts the cache when a product is updated" do
    product.update(updated_at: 1.day.from_now)
    visit products_path

    # Cache rewrites (/products groups products by type):
    # - 1 x the updated product's card
    # - 1 x header navigation (the product's categories were touched)
    expect(cache_writes.count).to eq(2)
  end

  it "busts the cache when all products are soft-deleted" do
    product.discard
    product2.discard
    visit products_path

    # Cache rewrites:
    # - 1 x header navigation (the product's categories were touched);
    #   removed products' cards are simply not rendered
    expect(cache_writes.count).to eq(1)
  end

  it "busts the cache when the newest product is soft-deleted" do
    product.discard
    visit products_path

    # Cache rewrites:
    # - 1 x header navigation (the product's categories were touched);
    #   removed products' cards are simply not rendered
    expect(cache_writes.count).to eq(1)
  end

  it "busts the cache when an older product is soft-deleted" do
    product2.discard
    visit products_path

    # Cache rewrites:
    # - 1 x header navigation (the product's categories were touched);
    #   removed products' cards are simply not rendered
    expect(cache_writes.count).to eq(1)
  end
end
