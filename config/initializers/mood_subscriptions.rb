# frozen_string_literal: true

Rails.application.config.to_prepare do
  Spree::LineItem.prepend(Mood::LineItemSubscription) unless Spree::LineItem < Mood::LineItemSubscription
  Spree::Order.prepend(Mood::OrderSubscriptions) unless Spree::Order < Mood::OrderSubscriptions

  hooks = Spree::Config.line_item_comparison_hooks
  Spree::Config.line_item_comparison_hooks = hooks + [ :same_subscription_choice? ] unless hooks.include?(:same_subscription_choice?)
end

# Turn each subscribed line into a subscription when its first order completes.
Rails.application.config.after_initialize do
  Spree::Bus.subscribe(:order_finalized) do |event|
    order = event.payload[:order]
    Mood::Subscription.create_from_order!(order) unless order.renewal?
  end

  # Hourly renewals in the web server (not in tests, consoles or rake tasks).
  if defined?(Rails::Server) && ENV["SUBSCRIPTION_SCHEDULER"] != "off"
    Mood::SubscriptionScheduler.start
  end
end
