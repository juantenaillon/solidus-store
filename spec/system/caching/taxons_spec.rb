# frozen_string_literal: true

require "solidus_storefront_spec_helper"

RSpec.describe "taxons", type: :system, caching: true do
  let!(:taxonomy) { create(:taxonomy) }
  let!(:taxon) { create(:taxon, taxonomy: taxonomy) }

  # The category sidebar is on taxon pages (/products groups by type instead).
  let(:taxon_page) { nested_taxons_path(taxon.permalink) }

  before do
    # Warm up the cache
    visit taxon_page

    clear_cache_events
  end

  it "busts the cache when a taxon changes" do
    taxon.touch(:updated_at)

    visit taxon_page
    # Cache rewrites on the taxon page:
    # - 2 x categories sidebar (taxonomy + tree)
    # - 1 x taxon page
    # - 1 x header navigation
    expect(cache_writes.count).to eq(4)
  end

  it "busts the cache when max_level_in_taxons_menu conf changes" do
    stub_spree_preferences(max_level_in_taxons_menu: 5)
    visit taxon_page

    # Cache rewrites:
    # - 2 x categories component
    expect(cache_writes.count).to eq(2)
  end
end
