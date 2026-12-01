# frozen_string_literal: true

module Mood
  # Which U.S. states a product may be sold and shipped to.
  #
  # The list comes from the "Allowed states" product property (imported from
  # Mood's `custom.allowed_states` Shopify metafield), e.g. "AZ, DC, FL".
  # A product without the property is sellable everywhere.
  module StateAvailability
    PROPERTY = "Allowed states"

    module_function

    def allowed?(product, state_abbr)
      return true if state_abbr.blank?

      states = allowed_states(product)
      states.nil? || states.include?(state_abbr.upcase)
    end

    # nil means "no restriction"
    def allowed_states(product)
      parse(product.property(PROPERTY))
    end

    def parse(value)
      return nil if value.blank?

      value.split(",").map { |s| s.strip.upcase }.compact_blank
    end

    # Hides products that can't be sold in the visitor's state.
    def filter(scope, state_abbr)
      return scope if state_abbr.blank?

      restricted = restricted_product_ids(state_abbr.upcase)
      restricted.empty? ? scope : scope.where.not(id: restricted)
    end

    def restricted_product_ids(state_abbr)
      Spree::ProductProperty.joins(:property)
        .where(spree_properties: { name: PROPERTY })
        .pluck(:product_id, :value)
        .filter_map { |id, value| id if (states = parse(value)) && !states.include?(state_abbr) }
    end

    def us_states
      Spree::Country.find_by(iso: "US")&.states&.order(:name) || Spree::State.none
    end
  end
end
