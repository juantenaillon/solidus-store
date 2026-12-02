# frozen_string_literal: true

require "solidus_storefront_spec_helper"

RSpec.describe Mood::SubscriptionRenewal, :subscriptions do
  let!(:store) { create(:store) }
  let(:user) { create(:user) }
  let(:original) { create(:completed_order_with_totals, user: user) }
  let(:variant) { original.line_items.first.variant }
  let(:card) { create(:credit_card, user: user, gateway_customer_profile_id: "BGS-1234") }
  let(:subscription) do
    Mood::Subscription.create!(user: user, variant: variant, original_order: original, quantity: 2, interval_weeks: 4,
                               next_order_on: Date.current, ship_address: original.ship_address,
                               bill_address: original.bill_address)
  end

  before do
    original.update_columns(date_of_birth: 30.years.ago.to_date)
    variant.stock_items.update_all(count_on_hand: 50, backorderable: true)
    user.wallet.add(card)
    user.wallet.default_wallet_payment_source = user.wallet.wallet_payment_sources.first
  end

  it "places a completed renewal order at 15% off, charged to the saved card" do
    result = described_class.new(subscription).call
    expect(result[:status]).to eq(:renewed), result[:message]

    order = subscription.renewal_orders.last
    expect(order).to be_complete
    line = order.line_items.first
    expect([ line.variant, line.quantity, line.subscription_discount_percent ]).to eq([ variant, 2, 15 ])
    expect(line.price).to eq(Mood::Subscription.discounted(variant.price, 15))
    expect(order.payments.first.source).to eq(card)
    expect(subscription.reload).to have_attributes(renewals_count: 1, next_order_on: Date.current + 4.weeks)
  end

  it "renews everything that's due in one run" do
    subscription
    expect(described_class.run_due).to eq(renewed: 1, failed: 0)
    expect(described_class.run_due).to eq(renewed: 0, failed: 0) # not due again for 4 weeks
  end

  it "fails (and retries tomorrow) when there's no saved card" do
    user.wallet.remove(card)
    result = described_class.new(subscription).call
    expect(result).to include(status: :failed, message: "No saved card to charge")
    expect(subscription.reload).to have_attributes(failed_attempts: 1, next_order_on: Date.current + 1)
  end

  it "won't ship to a state where the product isn't allowed any more" do
    variant.product.set_property("Allowed states", "ZZ")
    result = described_class.new(subscription).call
    expect(result[:status]).to eq(:failed)
    expect(result[:message]).to include("We can't ship these items")
    expect(Spree::Order.where(mood_subscription_id: subscription.id).complete).to be_empty
  end

  it "leaves cancelled subscriptions alone" do
    subscription.cancel!
    expect(described_class.run_due).to eq(renewed: 0, failed: 0)
  end
end
