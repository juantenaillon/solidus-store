# frozen_string_literal: true

require "rails_helper"

RSpec.describe Mood::CardFacts do
  let(:product) { create(:product) }

  def with_property(name, value)
    property = Spree::Property.find_by(name: name) || create(:property, name: name)
    product.product_properties.create!(property: property, value: value)
    product
  end

  describe "#potency" do
    {
      "Mild" => [ "Low", 1 ],
      "Medium" => [ "Mid", 2 ],
      "HIgh" => [ "Strong", 3 ],
      "Medium, High" => [ "Mid–Strong", 3 ],
      "Low, Medium, High" => [ "Low–Strong", 3 ]
    }.each do |value, (label, level)|
      it "shows #{value.inspect} as #{label}" do
        potency = described_class.new(with_property("Potency", value)).potency
        expect([ potency.label, potency.level ]).to eq([ label, level ])
      end
    end

    it "is nil without a recognisable potency" do
      expect(described_class.new(product).potency).to be_nil
      expect(described_class.new(with_property("Potency", "Unknown")).potency).to be_nil
    end

    it "reads preloaded properties without querying" do
      with_property("Potency", "High")
      loaded = Spree::Product.includes(product_properties: :property).find(product.id)
      facts = described_class.new(loaded)
      expect(facts.potency.label).to eq("Strong")
    end
  end

  describe "#moods" do
    it "lists up to two Moods taxons, ignoring other taxonomies" do
      moods = create(:taxonomy, name: "Moods")
      categories = create(:taxonomy, name: "Categories")
      product.taxons << create(:taxon, name: "Gummies", taxonomy: categories, parent: categories.root)
      %w[Chill Happy Social].each { |name| product.taxons << create(:taxon, name: name, taxonomy: moods, parent: moods.root) }

      expect(described_class.new(product.reload).moods).to eq(%w[Chill Happy])
    end

    it "is empty when there is no Moods taxonomy" do
      expect(described_class.new(product).moods).to eq([])
    end
  end

  it "combines the imported rating with approved reviews" do
    with_property("Rating", "4.0 (3 reviews)")
    user = create(:user)
    Mood::Review.create!(product: product, user: user, rating: 5, title: "Great", body: "Really great stuff", approved_at: Time.current)

    rating = described_class.new(Spree::Product.includes(product_properties: :property).find(product.id)).rating
    expect([ rating.average, rating.count ]).to eq([ 4.3, 4 ])
  end
end
