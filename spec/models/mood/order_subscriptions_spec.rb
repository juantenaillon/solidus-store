# frozen_string_literal: true

require "solidus_storefront_spec_helper"

RSpec.describe Mood::OrderSubscriptions, :subscriptions do
  let(:order) { create(:order_with_line_items, line_items_count: 1) }

  before { order.line_items.first.update!(subscription_interval_weeks: 4, subscription_discount_percent: 25) }

  it "needs an account to check out a subscription" do
    order.assign_attributes(user: nil, state: "delivery")
    expect(order).not_to be_valid
    expect(order.errors.full_messages.join).to include("Subscriptions need an account")
  end

  it "needs consent to automatic renewal to complete" do
    order.update_column(:state, "confirm")
    order.state = "complete"
    expect(order).not_to be_valid
    expect(order.errors.full_messages.join).to include("agree to automatic renewal")

    order.auto_renew_consented_at = Time.current
    expect(order).to be_valid
  end

  it "doesn't ask for consent on one-time orders" do
    order.line_items.first.update!(subscription_interval_weeks: nil)
    order.update_column(:state, "confirm")
    order.state = "complete"
    expect(order).to be_valid
  end
end
