# frozen_string_literal: true

# The "Deliver to" state a visitor picked in the header. Used to hide products
# that can't ship there. Checkout always re-checks against the real shipping
# address, so this is a convenience, not the enforcement.
module ShipStateSelection
  extend ActiveSupport::Concern

  COOKIE = :ship_state

  included do
    helper_method :current_ship_state
  end

  private

  def current_ship_state
    return @current_ship_state if defined?(@current_ship_state)

    abbr = cookies[COOKIE].to_s.upcase
    @current_ship_state = Mood::StateAvailability.us_states.find_by(abbr: abbr) if abbr.present?
  end

  def current_ship_state_abbr
    current_ship_state&.abbr
  end
end
