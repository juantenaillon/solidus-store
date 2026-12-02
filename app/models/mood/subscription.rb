# frozen_string_literal: true

module Mood
  # Subscribe & save: a product delivered every 4 or 8 weeks.
  # First order 25% off, every renewal 15% off, until the customer cancels.
  class Subscription < ApplicationRecord
    self.table_name = "mood_subscriptions"

    INTERVALS = [ 4, 8 ].freeze
    DEFAULT_INTERVAL = 4
    FIRST_ORDER_DISCOUNT = 25
    RENEWAL_DISCOUNT = 15
    MAX_FAILED_ATTEMPTS = 3
    NOT_SUBSCRIBABLE_CATEGORIES = [ "Merch" ].freeze

    belongs_to :user, class_name: Spree::UserClassHandle.new
    belongs_to :variant, class_name: "Spree::Variant"
    belongs_to :original_order, class_name: "Spree::Order"
    belongs_to :ship_address, class_name: "Spree::Address", optional: true
    belongs_to :bill_address, class_name: "Spree::Address", optional: true
    has_many :renewal_orders, class_name: "Spree::Order", foreign_key: :mood_subscription_id, inverse_of: false

    validates :interval_weeks, inclusion: { in: INTERVALS }
    validates :status, inclusion: { in: %w[active paused cancelled] }
    validates :quantity, numericality: { greater_than: 0 }

    scope :active, -> { where(status: "active") }
    scope :due, ->(on = Date.current) { active.where(next_order_on: ..on) }
    scope :current, -> { where.not(status: "cancelled") }

    def self.enabled?
      Rails.configuration.x.subscriptions_enabled != false
    end

    # Merch (caps, mugs, trays) is one-time only.
    def self.eligible?(product)
      enabled? && product.taxons.none? { |taxon| NOT_SUBSCRIBABLE_CATEGORIES.include?(taxon.name) }
    end

    def self.discounted(amount, percent)
      (amount.to_d * (100 - percent) / 100).round(2)
    end

    # Sets a subscription line's discounted price on the server. (Solidus only
    # lets permitted attributes through cart options, and price must never be
    # one of them: customers could set their own.)
    def self.price_line_item!(line_item, percent:, interval_weeks: nil)
      list = line_item.variant.price_for_options(line_item.pricing_options)&.amount or return line_item
      line_item.update!(subscription_interval_weeks: interval_weeks, subscription_discount_percent: percent,
                        list_price: list, price: discounted(list, percent))
      line_item.order.recalculate
      line_item
    end

    # Called when an order completes: one subscription per subscribed line.
    def self.create_from_order!(order)
      return unless order.user

      order.line_items.select(&:subscription?).each do |line_item|
        create!(
          user: order.user, variant: line_item.variant, original_order: order, quantity: line_item.quantity,
          interval_weeks: line_item.subscription_interval_weeks,
          ship_address: order.ship_address, bill_address: order.bill_address,
          next_order_on: Date.current + line_item.subscription_interval_weeks.weeks
        )
      end
    end

    def product
      variant.product
    end

    def cancelled?
      status == "cancelled"
    end

    def renewal_price
      list = variant.price_for_options(Spree::Config.pricing_options_class.new)&.amount
      list && self.class.discounted(list, RENEWAL_DISCOUNT)
    end

    def change_interval!(weeks)
      weeks = weeks.to_i
      raise ArgumentError, "Choose every 4 or 8 weeks" unless INTERVALS.include?(weeks)

      update!(next_order_on: next_order_on - interval_weeks.weeks + weeks.weeks, interval_weeks: weeks)
    end

    def skip_next!
      update!(next_order_on: next_order_on + interval_weeks.weeks)
    end

    def cancel!
      update!(status: "cancelled", cancelled_at: Time.current)
    end

    def resume!
      update!(status: "active", failed_attempts: 0, last_error: nil,
              next_order_on: [ next_order_on, Date.current ].max)
    end

    def record_renewal!(order)
      update!(renewals_count: renewals_count + 1, last_renewed_at: Time.current, failed_attempts: 0,
              last_error: nil, next_order_on: Date.current + interval_weeks.weeks)
      order
    end

    # Retries the next day; after 3 failures the subscription is paused.
    def record_failure!(message)
      attempts = failed_attempts + 1
      update!(failed_attempts: attempts, last_error: message.to_s.truncate(500),
              status: attempts >= MAX_FAILED_ATTEMPTS ? "paused" : status,
              next_order_on: Date.current + 1.day)
    end
  end
end
