# frozen_string_literal: true

module Admin
  # See every subscription; renew one now or run all due renewals (handy on
  # staging, where you can't wait four weeks).
  class SubscriptionsController < Spree::Admin::BaseController
    def index
      @subscriptions = Mood::Subscription.includes(:user, variant: :product).order(:status, :next_order_on).limit(200)
      @due_count = Mood::Subscription.due.count
    end

    def renew
      result = Mood::SubscriptionRenewal.new(Mood::Subscription.find(params[:id])).call
      if result[:status] == :renewed
        redirect_to admin_subscriptions_path, notice: "Renewal order #{result[:message]} placed."
      else
        redirect_to admin_subscriptions_path, alert: "Renewal failed: #{result[:message]}"
      end
    end

    def run_due
      result = Mood::SubscriptionRenewal.run_due
      redirect_to admin_subscriptions_path, notice: "Renewals placed: #{result[:renewed]}, failed: #{result[:failed]}."
    end

    private

    def model_class
      Mood::Subscription
    end
  end
end
