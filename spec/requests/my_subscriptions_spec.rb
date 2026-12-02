# frozen_string_literal: true

require "solidus_storefront_spec_helper"

RSpec.describe "My subscriptions", :subscriptions, type: :request do
  let(:user) { create(:user) }
  let(:order) { create(:completed_order_with_totals, user: user) }
  let!(:subscription) do
    Mood::Subscription.create!(user: user, variant: order.line_items.first.variant, original_order: order,
                               interval_weeks: 4, next_order_on: Date.current + 10)
  end

  before { create(:store) }

  it "needs sign-in" do
    get account_subscriptions_path
    expect(response).to redirect_to(login_path)
  end

  context "signed in" do
    before { sign_in(user) }

    it "lists subscriptions with the next order date" do
      get account_subscriptions_path
      expect(response.body).to include(subscription.product.name)
      expect(response.body).to include("Next order")
    end

    it "changes cadence, skips and cancels" do
      patch account_subscription_path(subscription), params: { interval_weeks: 8 }
      expect(subscription.reload.interval_weeks).to eq(8)
      patch skip_account_subscription_path(subscription)
      expect(subscription.reload.next_order_on).to eq(Date.current + 10 + 4.weeks + 8.weeks)
      patch cancel_account_subscription_path(subscription)
      expect(subscription.reload).to be_cancelled
    end

    it "refuses a cadence that isn't offered" do
      patch account_subscription_path(subscription), params: { interval_weeks: 6 }
      expect(flash[:alert]).to eq("Choose every 4 or 8 weeks")
      expect(subscription.reload.interval_weeks).to eq(4)
    end

    it "resumes a paused subscription" do
      subscription.update!(status: "paused", failed_attempts: 3, last_error: "Card declined", next_order_on: Date.current - 5)
      patch resume_account_subscription_path(subscription)

      expect(subscription.reload).to have_attributes(status: "active", failed_attempts: 0, last_error: nil,
                                                     next_order_on: Date.current)
    end

    it "can't touch someone else's subscription" do
      other = create(:user)
      sign_in(other)
      patch cancel_account_subscription_path(subscription)
      expect(response).to have_http_status(:not_found)
      expect(subscription.reload).not_to be_cancelled
    end
  end
end
