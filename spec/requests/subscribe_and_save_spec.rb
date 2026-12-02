# frozen_string_literal: true

require "solidus_storefront_spec_helper"

RSpec.describe "Subscribe & save", :subscriptions, type: :request do
  let(:product) { create(:product_in_stock, name: "Sleep Gummies", price: 64) }
  let(:variant) { product.master }

  before { create(:store) }

  def add(**params)
    post cart_line_items_path, params: { variant_id: variant.id, quantity: 1 }.merge(params)
  end

  def lines
    Spree::Order.last.line_items.order(:id)
  end

  it "adds a subscription at 25% off, remembering the cadence" do
    add(purchase_type: "subscription", subscription_interval_weeks: 8)

    expect(lines.map { |l| [ l.price.to_f, l.list_price.to_f, l.subscription_interval_weeks ] }).to eq([ [ 48.0, 64.0, 8 ] ])
  end

  it "keeps a one-time purchase of the same item on its own line at full price" do
    add(purchase_type: "subscription", subscription_interval_weeks: 4)
    add(purchase_type: "subscription", subscription_interval_weeks: 4)
    add(purchase_type: "one_time")

    expect(lines.map { |l| [ l.quantity, l.price.to_f, l.subscription_interval_weeks ] })
      .to eq([ [ 2, 48.0, 4 ], [ 1, 64.0, nil ] ])
  end

  it "falls back to every 4 weeks for an unknown cadence" do
    add(purchase_type: "subscription", subscription_interval_weeks: 2)
    expect(lines.first.subscription_interval_weeks).to eq(4)
  end

  it "won't subscribe to merch" do
    product.taxons << create(:taxon, name: "Merch")
    add(purchase_type: "subscription")
    expect(lines.first).to have_attributes(subscription_interval_weeks: nil, price: 64)
  end

  it "ignores a price sent from the browser" do
    add(purchase_type: "one_time", price: 1, options: { price: 1 })
    expect(lines.first.price).to eq(64)
  end
end
