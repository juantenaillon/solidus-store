# frozen_string_literal: true

module Mood
  # Spree::Order: subscription items must be bought from an account (so they
  # can be managed and renewed), with explicit consent to automatic renewal.
  module OrderSubscriptions
    def self.prepended(base)
      base.belongs_to :mood_subscription, class_name: "Mood::Subscription", optional: true
      base.validate :subscriptions_need_an_account, if: :subscription_checkout_check?
      base.validate :subscriptions_need_consent, if: :completing_with_subscriptions?
    end

    def subscription_items?
      line_items.any?(&:subscription?)
    end

    def renewal?
      mood_subscription_id.present?
    end

    # Spree::Config.line_item_comparison_hooks: keeps a subscription and a
    # one-time purchase of the same product as separate cart lines.
    def same_subscription_choice?(line_item, options)
      line_item.subscription_interval_weeks == (options || {})[:subscription_interval_weeks]
    end

    private

    def subscription_checkout_check?
      subscription_items? && %w[address delivery payment confirm].include?(state)
    end

    def completing_with_subscriptions?
      state == "complete" && will_save_change_to_state? && subscription_items? && !renewal?
    end

    def subscriptions_need_an_account
      errors.add(:base, I18n.t("mood.subscriptions.need_account")) if user.blank?
    end

    def subscriptions_need_consent
      errors.add(:base, I18n.t("mood.subscriptions.need_consent")) if auto_renew_consented_at.blank?
    end
  end
end
