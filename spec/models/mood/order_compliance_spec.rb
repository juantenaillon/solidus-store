# frozen_string_literal: true

require "solidus_storefront_spec_helper"

RSpec.describe Mood::OrderCompliance do
  let(:texas) { create(:state, name: "Texas", state_code: "TX") }
  let(:florida) { create(:state, name: "Florida", state_code: "FL", country: texas.country) }
  let(:order) { create(:order_with_line_items, line_items_count: 1, state: "address") }
  let(:product) { order.line_items.first.product }

  def ship_to(state)
    order.ship_address = build(:address, state: state, country: state.country)
  end

  describe "age (storefront checkout)" do
    before { order.require_age_check = true }

    it "requires a date of birth to leave the address step" do
      order.state = "delivery"
      expect(order).not_to be_valid
      expect(order.errors[:date_of_birth]).to be_present
    end

    it "blocks buyers under 21" do
      order.assign_attributes(state: "delivery", date_of_birth: 21.years.ago.to_date + 1.day)
      expect(order).not_to be_valid
      expect(order.errors.full_messages).to include("You must be 21 or older to place an order.")
    end

    it "accepts buyers who are 21 today or older" do
      order.assign_attributes(state: "delivery", date_of_birth: 21.years.ago.to_date)
      expect(order).to be_valid
    end

    it "is not asked for admin-created orders" do
      order.require_age_check = false
      order.state = "delivery"
      expect(order).to be_valid
    end
  end

  describe "shipping state" do
    before { product.set_property("Allowed states", "FL, NY") }

    it "blocks checkout when an item can't ship to the address's state" do
      ship_to(texas)
      order.state = "delivery"

      expect(order).not_to be_valid
      expect(order.errors.full_messages.join).to include("We can't ship these items to Texas: #{product.name}")
    end

    it "allows checkout when every item may ship there" do
      ship_to(florida)
      order.state = "delivery"
      expect(order).to be_valid
    end

    it "blocks completing an order, not just the earlier steps" do
      ship_to(texas)
      order.update_column(:state, "confirm")
      order.state = "complete"
      expect(order).not_to be_valid
    end

    it "never touches orders that are already completed" do
      order.update_columns(state: "complete", completed_at: Time.current)
      ship_to(texas)
      expect(order).to be_valid
    end
  end
end
