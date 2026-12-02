# frozen_string_literal: true

# "Shop by need" homepage (direction A): hero, need tiles, format chips,
# bestsellers with quick add, social proof and bundles.
class HomeController < StoreController
  helper "spree/products"
  respond_to :html

  def index
    @needs = mood_storefront.needs
    @categories = mood_storefront.categories
    @bestsellers = mood_storefront.bestsellers
    @bundles = mood_storefront.bundles
  end
end
