# frozen_string_literal: true

module Mood
  # Places one renewal order for a subscription: same item and quantity at
  # 15% off, shipped to the subscription's address, paid with the customer's
  # saved card. Runs the same age and state checks as a normal checkout.
  class SubscriptionRenewal
    Error = Class.new(StandardError)

    def self.run_due(on: Date.current, logger: Rails.logger)
      results = Subscription.due(on).includes(:user, variant: :product).find_each.map do |subscription|
        new(subscription).call.tap { |r| logger.info("[subscriptions] ##{subscription.id}: #{r[:status]} #{r[:message]}") }
      end
      { renewed: results.count { |r| r[:status] == :renewed }, failed: results.count { |r| r[:status] == :failed } }
    end

    def initialize(subscription)
      @subscription = subscription
    end

    def call
      order = nil
      ActiveRecord::Base.transaction(requires_new: true) do
        order = place_order!
      end
      @subscription.record_renewal!(order)
      { status: :renewed, order: order, message: order.number }
    rescue StandardError => e
      @subscription.record_failure!(e.message)
      { status: :failed, message: e.message }
    end

    private

    def place_order!
      raise Error, "Subscription is #{@subscription.status}" unless @subscription.status == "active"

      variant = @subscription.variant
      raise Error, "#{variant.product.name} is no longer for sale" unless variant.product.available?

      @subscription.renewal_price or raise Error, "No price for #{variant.sku}"
      original = @subscription.original_order

      order = Spree::Order.create!(
        user: @subscription.user, email: @subscription.user.email, store: original.store || Spree::Store.default,
        mood_subscription_id: @subscription.id, date_of_birth: original.date_of_birth,
        ship_address: @subscription.ship_address || original.ship_address,
        bill_address: @subscription.bill_address || original.bill_address
      )
      order.require_age_check = true
      line_item = order.contents.add(variant, @subscription.quantity)
      Subscription.price_line_item!(line_item, percent: Subscription::RENEWAL_DISCOUNT)

      advance!(order, to: "payment")
      order.add_default_payment_from_wallet
      raise Error, "No saved card to charge" if order.payments.valid.empty?

      advance!(order, to: "confirm")
      order.complete!
      order
    end

    def advance!(order, to:)
      steps = order.checkout_steps
      while steps.index(order.state).to_i < steps.index(to).to_i
        next if order.next

        raise Error, (order.errors.full_messages.presence || [ "Could not move past #{order.state}" ]).to_sentence
      end
    end
  end
end
