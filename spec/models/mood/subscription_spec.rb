# frozen_string_literal: true

require "solidus_storefront_spec_helper"

RSpec.describe Mood::Subscription, :subscriptions do
  let(:user) { create(:user) }
  let(:order) { create(:completed_order_with_totals, user: user) }
  let(:subscription) do
    described_class.create!(user: user, variant: order.line_items.first.variant, original_order: order,
                            interval_weeks: 4, next_order_on: Date.new(2026, 12, 30))
  end

  it "excludes merch from subscriptions" do
    merch = create(:product, taxons: [ create(:taxon, name: "Merch") ])
    gummies = create(:product, taxons: [ create(:taxon, name: "Gummies") ])
    expect(described_class.eligible?(merch)).to be(false)
    expect(described_class.eligible?(gummies)).to be(true)
  end

  it "takes 25% off the first order and 15% off renewals" do
    expect(described_class.discounted(64, described_class::FIRST_ORDER_DISCOUNT)).to eq(48)
    expect(described_class.discounted(64, described_class::RENEWAL_DISCOUNT)).to eq(54.4)
  end

  it "moves the next order when the cadence changes, and when a delivery is skipped" do
    subscription.change_interval!(8)
    expect(subscription.next_order_on).to eq(Date.new(2027, 1, 27))
    subscription.skip_next!
    expect(subscription.next_order_on).to eq(Date.new(2027, 3, 24))
    expect { subscription.change_interval!(6) }.to raise_error(ArgumentError)
  end

  it "stops renewing when cancelled" do
    subscription.cancel!
    expect(described_class.due(Date.new(2027, 6, 1))).to be_empty
  end

  it "retries the next day and pauses after 3 failed renewals" do
    2.times { subscription.record_failure!("Card declined") }
    expect(subscription).to have_attributes(status: "active", failed_attempts: 2, next_order_on: Date.current + 1)
    subscription.record_failure!("Card declined")
    expect(subscription.status).to eq("paused")
  end

  it "creates one subscription per subscribed line when the first order completes" do
    line = order.line_items.first
    line.update!(subscription_interval_weeks: 8, subscription_discount_percent: 25)
    described_class.create_from_order!(order)

    created = described_class.last
    expect(created).to have_attributes(user: user, variant: line.variant, quantity: line.quantity,
                                       interval_weeks: 8, next_order_on: Date.current + 8.weeks)
  end
end
