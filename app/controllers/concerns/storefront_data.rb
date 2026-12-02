# frozen_string_literal: true

# One Mood::Storefront per request, shared by the header nav and the homepage,
# so its data is loaded once.
module StorefrontData
  extend ActiveSupport::Concern

  included do
    helper_method :mood_storefront
  end

  private

  def mood_storefront
    @mood_storefront ||= Mood::Storefront.new(
      pricing_options: current_pricing_options,
      ship_state: current_ship_state&.abbr
    )
  end
end
