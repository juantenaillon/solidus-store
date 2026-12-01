# frozen_string_literal: true

module Mood
  # Checkout rules for selling THC products:
  #  - the buyer must be 21 or older (date of birth entered at checkout);
  #  - every item must be allowed in the shipping address's state.
  # Both apply while an order moves through checkout (delivery, payment,
  # confirm) and when it completes, never to orders already completed.
  module OrderCompliance
    MINIMUM_AGE = 21
    CHECKOUT_STATES = %w[delivery payment confirm].freeze

    def self.prepended(base)
      # Set by the storefront checkout. Admin-created orders don't ask for a
      # date of birth.
      base.attr_accessor :require_age_check

      base.validate :buyer_is_of_age, if: :age_check_applies?
      base.validate :items_allowed_in_ship_state, if: :checking_out?
    end

    def buyer_age_ok?
      date_of_birth.present? && date_of_birth <= MINIMUM_AGE.years.ago.to_date
    end

    private

    def checking_out?
      CHECKOUT_STATES.include?(state) || (state == "complete" && will_save_change_to_state?)
    end

    def age_check_applies?
      require_age_check && checking_out?
    end

    def buyer_is_of_age
      if date_of_birth.blank?
        errors.add(:date_of_birth, :blank)
      elsif !buyer_age_ok?
        errors.add(:base, I18n.t("mood.compliance.under_age", age: MINIMUM_AGE))
      end
    end

    def items_allowed_in_ship_state
      state_record = ship_address&.state
      return if state_record.blank?

      blocked = line_items.map(&:product).uniq.reject { |p| StateAvailability.allowed?(p, state_record.abbr) }
      return if blocked.empty?

      errors.add(:base, I18n.t("mood.compliance.not_allowed_in_state",
                               state: state_record.name, products: blocked.map(&:name).to_sentence))
    end
  end
end
