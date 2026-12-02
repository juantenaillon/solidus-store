# frozen_string_literal: true

require "solidus_storefront_spec_helper"

RSpec.describe "Admin subscriptions", :subscriptions, type: :request do
  let(:customer) { create(:user) }
  let(:order) { create(:completed_order_with_totals, user: customer) }
  let!(:subscription) do
    Mood::Subscription.create!(user: customer, variant: order.line_items.first.variant, original_order: order,
                               interval_weeks: 4, next_order_on: Date.current)
  end

  before { create(:store) }

  context "as an admin" do
    before { sign_in(create(:admin_user)) }

    it "lists subscriptions and how many are due" do
      get "/admin/subscriptions"
      expect(response).to have_http_status(:ok)
      expect(response.body).to include(customer.email).and include("1 due today or earlier")
    end

    it "renews one subscription now" do
      allow(Mood::SubscriptionRenewal).to receive(:new).with(subscription)
        .and_return(instance_double(Mood::SubscriptionRenewal, call: { status: :renewed, message: "R123" }))

      post "/admin/subscriptions/#{subscription.id}/renew"
      expect(response).to redirect_to("/admin/subscriptions")
      expect(flash[:notice]).to eq("Renewal order R123 placed.")
    end

    it "explains a failed renewal" do
      allow(Mood::SubscriptionRenewal).to receive(:new)
        .and_return(instance_double(Mood::SubscriptionRenewal, call: { status: :failed, message: "No saved card to charge" }))

      post "/admin/subscriptions/#{subscription.id}/renew"
      expect(flash[:alert]).to eq("Renewal failed: No saved card to charge")
    end

    it "runs every due renewal" do
      allow(Mood::SubscriptionRenewal).to receive(:run_due).and_return(renewed: 2, failed: 1)

      post "/admin/subscriptions/run_due"
      expect(flash[:notice]).to eq("Renewals placed: 2, failed: 1.")
    end
  end

  it "is admin only" do
    sign_in(customer)
    post "/admin/subscriptions/run_due"
    expect(response).not_to have_http_status(:ok)
    get "/admin/subscriptions"
    expect(response.body).not_to include(customer.email)
  end
end
