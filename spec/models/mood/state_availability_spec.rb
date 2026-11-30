# frozen_string_literal: true

require "solidus_storefront_spec_helper"

RSpec.describe Mood::StateAvailability do
  let(:gummies) { create(:product, name: "THC Gummies") }
  let(:cap) { create(:product, name: "Mood Cap") }

  before { gummies.set_property("Allowed states", "AZ, FL, NY") }

  it "allows a product only in its listed states" do
    expect(described_class.allowed?(gummies, "FL")).to be(true)
    expect(described_class.allowed?(gummies, "fl")).to be(true)
    expect(described_class.allowed?(gummies, "TX")).to be(false)
  end

  it "treats products without a list as sellable everywhere" do
    expect(described_class.allowed?(cap, "TX")).to be(true)
  end

  it "allows everything when no state is chosen" do
    expect(described_class.allowed?(gummies, nil)).to be(true)
  end

  it "doesn't match one state's code inside another's" do
    gummies.set_property("Allowed states", "MAINE-ISH, IA")
    expect(described_class.allowed?(gummies, "IA")).to be(true)
    expect(described_class.allowed?(gummies, "MA")).to be(false)
  end

  it "filters a product scope to what can ship to a state" do
    cap
    expect(described_class.filter(Spree::Product.all, "TX")).to contain_exactly(cap)
    expect(described_class.filter(Spree::Product.all, "NY")).to contain_exactly(cap, gummies)
    expect(described_class.filter(Spree::Product.all, nil)).to contain_exactly(cap, gummies)
  end
end
