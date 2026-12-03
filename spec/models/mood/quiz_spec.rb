# frozen_string_literal: true

require "rails_helper"

RSpec.describe Mood::Quiz do
  def taxon(taxonomy_name, name)
    taxonomy = Spree::Taxonomy.find_by(name: taxonomy_name) || create(:taxonomy, name: taxonomy_name)
    create(:taxon, name: name, taxonomy: taxonomy, parent: taxonomy.root)
  end

  def product(name, taxons:, potency: nil, rating: nil, allowed_states: nil)
    create(:product, name: name, taxons: taxons).tap do |p|
      { "Potency" => potency, "Rating" => rating, "Allowed states" => allowed_states }.compact.each do |prop, value|
        property = Spree::Property.find_by(name: prop) || create(:property, name: prop)
        p.product_properties.create!(property: property, value: value)
      end
    end
  end

  let(:gummies) { taxon("Categories", "Gummies") }
  let(:flower) { taxon("Categories", "Flower") }
  let(:merch) { taxon("Categories", "Merch") }
  let(:sleepy) { taxon("Moods", "Sleepy") }
  let(:chill) { taxon("Moods", "Chill") }
  let(:classic) { taxon("Moods", "Classic") }

  before do
    product("Sleep Gummies Mild", taxons: [ gummies, sleepy ], potency: "Mild", rating: "4.5 (100 reviews)")
    product("Sleep Gummies Strong", taxons: [ gummies, sleepy ], potency: "High", rating: "4.8 (900 reviews)")
    product("Night Flower", taxons: [ flower, sleepy ], potency: "Medium")
    product("Chill Gummies", taxons: [ gummies, chill ], potency: "Low, Medium, High")
    product("Classic Flower", taxons: [ flower, classic ], potency: "High")
    product("Sleepy Tee", taxons: [ merch, sleepy ])
  end

  def names(**answers)
    described_class.new(**answers).recommendations.map { |m| m.product.name }
  end

  describe "questions" do
    subject(:quiz) { described_class.new }

    it "words moods as goals, homepage order first, and offers no preference" do
      expect(quiz.goal_options.map(&:label)).to eq([ "Better Sleep", "Chill Out", "A Classic High", "Just exploring" ])
      expect(quiz.goal_options.first.value).to eq("sleepy")
    end

    it "offers product types except merch" do
      expect(quiz.format_options.map(&:label)).to eq([ "Gummies", "Flower", "No preference" ])
    end

    it "offers three strengths and not sure" do
      expect(quiz.strength_options.map(&:value)).to eq(%w[low mid high any])
    end
  end

  it "only shows products for the chosen goal, ranked by format then strength" do
    expect(names(goal: "sleepy", format: "gummies", strength: "low"))
      .to eq([ "Sleep Gummies Mild", "Sleep Gummies Strong", "Night Flower" ])
  end

  it "falls back to other matching answers when nothing brings on the goal" do
    Spree::Product.find_by(name: "Classic Flower").destroy
    expect(names(goal: "classic", format: "flower", strength: "high")).to eq([ "Night Flower", "Sleep Gummies Strong", "Chill Gummies" ])
  end

  it "counts a product sold in several strengths as matching each" do
    matches = described_class.new(goal: "chill", format: "any", strength: "mid").recommendations
    expect(matches.first.product.name).to eq("Chill Gummies")
    expect(matches.first.reasons).to eq([ "Chill Out", "Low–Strong potency" ])
  end

  it "gives partial credit to a neighbouring strength" do
    matches = described_class.new(goal: "any", format: "any", strength: "mid").recommendations
    scores = matches.to_h { |m| [ m.product.name, m.score ] }
    expect(scores).to include("Night Flower" => 2, "Chill Gummies" => 2, "Sleep Gummies Mild" => 1, "Sleep Gummies Strong" => 1)
  end

  it "leaves out other goals, and never shows merch" do
    expect(names(goal: "classic", format: "flower", strength: "high")).to eq([ "Classic Flower" ])
    expect(names(goal: "sleepy", format: "any", strength: "any")).not_to include("Sleepy Tee")
  end

  it "shows the best-rated products when there is no preference at all" do
    expect(names(goal: "any", format: "any", strength: "any").first).to eq("Sleep Gummies Strong")
  end

  it "hides products that can't ship to the visitor's state" do
    product("CA Only Sleep Gummies", taxons: [ gummies, sleepy ], potency: "Mild", allowed_states: "CA")
    expect(described_class.new(goal: "sleepy", format: "gummies", strength: "low", ship_state: "TX")
             .recommendations.map { |m| m.product.name }).not_to include("CA Only Sleep Gummies")
  end

  it "summarises the answers, skipping no preference" do
    quiz = described_class.new(goal: "sleepy", format: "any", strength: "high")
    expect(quiz).to be_answered
    expect(quiz.summary).to eq([ "Better Sleep", "Strong" ])
    expect(described_class.new(goal: "sleepy")).not_to be_answered
  end
end
