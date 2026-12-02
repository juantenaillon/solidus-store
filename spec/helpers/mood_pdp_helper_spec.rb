# frozen_string_literal: true

require "solidus_storefront_spec_helper"

RSpec.describe MoodPdpHelper, type: :helper do
  describe "#amount_quantity" do
    it "reads plain, decimal and multi-pack amounts" do
      expect(helper.amount_quantity("5")).to eq(5)
      expect(helper.amount_quantity("3.5")).to eq(3.5)
      expect(helper.amount_quantity("2 x 10ct")).to eq(20)
      expect(helper.amount_quantity("2 x 3.5g")).to eq(7)
      expect(helper.amount_quantity("Berry Mix")).to be_nil
    end
  end

  describe "#unit_price_label" do
    let(:pricing) { Spree::Config.pricing_options_class.new }
    let(:count) { create(:option_type, name: "count", presentation: "Count") }
    let(:grams) { create(:option_type, name: "grams", presentation: "Grams") }
    let(:color) { create(:option_type, name: "color", presentation: "Color") }

    def variant_with(option_type, value, price)
      create(:variant, price: price, option_values: [ create(:option_value, option_type: option_type, presentation: value, name: value) ])
    end

    it "prices per count, gram and multi-pack" do
      expect(helper.unit_price_label(variant_with(count, "5", 64), pricing)).to eq("$12.80/ct")
      expect(helper.unit_price_label(variant_with(grams, "3.5", 35), pricing)).to eq("$10.00/g")
      expect(helper.unit_price_label(variant_with(count, "2 x 10ct", 50), pricing)).to eq("$2.50/ct")
    end

    it "has no unit price for options that aren't an amount" do
      expect(helper.unit_price_label(variant_with(color, "Black", 25), pricing)).to be_nil
    end
  end
end
