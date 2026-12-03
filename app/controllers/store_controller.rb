# frozen_string_literal: true

class StoreController < Spree::BaseController
  include Spree::Core::ControllerHelpers::Pricing
  include Spree::Core::ControllerHelpers::Order
  include Taxonomies
  include AgeGate
  include ShipStateSelection
  include StorefrontData

  etag { config_locale }

  # The header's cart icon is fetched separately; under the age overlay it must
  # still load (it would otherwise pull the whole age-check page into the icon).
  skip_before_action :require_age_verification, only: :cart_link

  layout "storefront"

  def unauthorized
    render "shared/auth/unauthorized", layout: Spree::Config.layout, status: 401
  end

  def cart_link
    unless fresh_when(etag: current_order, template: "shared/cart/_link_to_cart")
      render partial: "shared/cart/link_to_cart"
    end
  end

  private

  # Product listings and search hide products that can't ship to the
  # visitor's chosen state.
  def build_searcher(params)
    super(params.merge(ship_state: current_ship_state_abbr))
  end

  def config_locale
    I18n.locale
  end

  def lock_order
    Spree::OrderMutex.with_lock!(@order) { yield }
  rescue Spree::OrderMutex::LockFailed
    flash[:error] = t("spree.order_mutex_error")
    redirect_to cart_path
  end
end
