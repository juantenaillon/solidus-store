# frozen_string_literal: true

module Mood
  # Spree::LineItem: a cart line bought as a subscription.
  module LineItemSubscription
    def subscription?
      subscription_interval_weeks.present?
    end

    def list_money
      Spree::Money.new(list_price, currency: currency) if list_price
    end
  end
end
