# frozen_string_literal: true

class CartLineItemsController < StoreController
  helper "spree/products", "orders"

  respond_to :html

  # Subscribe & save from the product page: the line is added at 25% off and
  # remembers its cadence. One-time purchases add no options.
  def subscription_choice(variant)
    return {} unless params[:purchase_type] == "subscription" && Mood::Subscription.eligible?(variant.product)

    weeks = params[:subscription_interval_weeks].to_i
    weeks = Mood::Subscription::DEFAULT_INTERVAL unless Mood::Subscription::INTERVALS.include?(weeks)
    { subscription_interval_weeks: weeks }
  end

  # Adds a new item to the order (creating a new order if none already exists)
  def create
    @order = current_order(create_order_if_necessary: true)
    authorize! :update, @order, cookies.signed[:guest_token]

    variant = Spree::Variant.find(params[:variant_id])
    quantity = params[:quantity].present? ? params[:quantity].to_i : 1

    # 2,147,483,647 is crazy. See issue https://github.com/spree/spree/issues/2695.
    if !quantity.between?(1, 2_147_483_647)
      @order.errors.add(:base, t("spree.please_enter_reasonable_quantity"))
    else
      begin
        subscription = subscription_choice(variant)
        # The interval is passed so a subscription and a one-time purchase of
        # the same item stay separate lines (see same_subscription_choice?).
        @line_item = @order.contents.add(variant, quantity, subscription.slice(:subscription_interval_weeks))
        if subscription.any?
          Mood::Subscription.price_line_item!(@line_item, percent: Mood::Subscription::FIRST_ORDER_DISCOUNT,
                                                          interval_weeks: subscription[:subscription_interval_weeks])
        end
      rescue ActiveRecord::RecordInvalid => error
        @order.errors.add(:base, error.record.errors.full_messages.join(", "))
      end
    end

    respond_to do |format|
      format.html do
        if @order.errors.any?
          flash[:error] = @order.errors.full_messages.join(", ")
          redirect_back_or_default(root_path)
          return
        else
          redirect_to cart_path
        end
      end
    end
  end
end
