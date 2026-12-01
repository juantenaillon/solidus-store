# frozen_string_literal: true

Rails.application.config.to_prepare do
  Spree::Order.prepend(Mood::OrderCompliance) unless Spree::Order < Mood::OrderCompliance

  # The storefront address step submits the buyer's date of birth.
  unless Spree::PermittedAttributes.checkout_address_attributes.include?(:date_of_birth)
    Spree::PermittedAttributes.checkout_address_attributes << :date_of_birth
  end
end
