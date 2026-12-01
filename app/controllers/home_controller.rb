# frozen_string_literal: true

# "Shop by need" homepage (direction A): hero, need tiles, format chips,
# bestsellers with quick add, social proof and bundles.
class HomeController < StoreController
  helper "spree/products"
  respond_to :html

  def index
    storefront = Mood::Storefront.new(pricing_options: current_pricing_options, ship_state: current_ship_state_abbr)
    @needs = storefront.needs
    @categories = storefront.categories
    @bestsellers = storefront.bestsellers
    @bundles = storefront.bundles
  end
end
