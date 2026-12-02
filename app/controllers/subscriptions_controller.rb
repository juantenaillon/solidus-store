# frozen_string_literal: true

# "My subscriptions": change cadence, skip the next delivery, or cancel.
class SubscriptionsController < StoreController
  before_action :require_user
  before_action :load_subscription, except: :index

  def index
    @subscriptions = spree_current_user_subscriptions.includes(variant: :product).order(created_at: :desc)
  end

  def update
    @subscription.change_interval!(params[:interval_weeks])
    redirect_to account_subscriptions_path, notice: t("mood.subscriptions.updated", weeks: @subscription.interval_weeks)
  rescue ArgumentError => e
    redirect_to account_subscriptions_path, alert: e.message
  end

  def skip
    @subscription.skip_next!
    redirect_to account_subscriptions_path,
                notice: t("mood.subscriptions.skipped", date: l(@subscription.next_order_on, format: :long))
  end

  def cancel
    @subscription.cancel!
    redirect_to account_subscriptions_path, notice: t("mood.subscriptions.cancelled")
  end

  def resume
    @subscription.resume!
    redirect_to account_subscriptions_path, notice: t("mood.subscriptions.resumed")
  end

  private

  def require_user
    return if spree_current_user

    store_location
    redirect_to login_path
  end

  def spree_current_user_subscriptions
    Mood::Subscription.where(user: spree_current_user)
  end

  def load_subscription
    @subscription = spree_current_user_subscriptions.find(params[:id])
  end
end
