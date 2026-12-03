# frozen_string_literal: true

require "solidus_storefront_spec_helper"

RSpec.describe Mood::ProductTypes do
  let(:categories) { create(:taxonomy, name: "Categories") }

  def category(name)
    create(:taxon, name: name, taxonomy: categories, parent: categories.root)
  end

  it "groups Shopify product types like mood.com, in its order, skipping ones the catalog lacks" do
    %w[Merch Cookies Gummies Beverages Treat Flower Tincture].each { |name| category(name) }

    types = described_class.new.all
    expect(types.map(&:name)).to eq([ "Gummies", "Flower", "Edibles", "Drinks & Drops", "Merch" ])
    expect(types.find { |t| t.name == "Edibles" }.taxons.map(&:name)).to contain_exactly("Cookies", "Treat")
    expect(types.map(&:slug)).to include("drinks-drops")
  end

  it "gives unknown categories a type of their own, after the known ones" do
    category("Gummies")
    category("Topicals")

    expect(described_class.new.all.map(&:name)).to eq([ "Gummies", "Topicals" ])
  end

  it "puts each product in one section, and uncategorized ones last" do
    gummies = category("Gummies")
    treat = category("Treat")
    sweet = create(:product, name: "Gummy", taxons: [ gummies ])
    cookie = create(:product, name: "Cookie", taxons: [ treat ])
    loose = create(:product, name: "Loose")

    groups = described_class.new.group([ loose, cookie, sweet ])
    expect(groups.map { |type, products| [ type.name, products.map(&:name) ] })
      .to eq([ [ "Gummies", [ "Gummy" ] ], [ "Edibles", [ "Cookie" ] ], [ "More products", [ "Loose" ] ] ])
  end
end
