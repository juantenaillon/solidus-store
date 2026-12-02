# frozen_string_literal: true

class ReviewsController < StoreController
  before_action :load_product
  # Throttle spam: at most 5 reviews per visitor per hour.
  rate_limit to: 5, within: 1.hour, only: :create,
             with: -> { redirect_to product_path(@product, anchor: "reviews"), alert: t("mood.reviews.slow_down") }

  def create
    unless spree_current_user
      redirect_to login_path, alert: t("mood.reviews.sign_in_first")
      return
    end

    review = Mood::Review.new(review_params.merge(product: @product, user: spree_current_user))
    if review.save
      flash[:success] = t("mood.reviews.thanks")
    else
      flash[:error] = review.errors.full_messages.to_sentence
    end
    redirect_to product_path(@product, anchor: "reviews")
  end

  private

  def load_product
    @product = Spree::Product.available.friendly.find(params[:product_id])
  end

  def review_params
    params.require(:review).permit(:rating, :title, :body)
  end
end
