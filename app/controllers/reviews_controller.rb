# frozen_string_literal: true

class ReviewsController < StoreController
  before_action :load_product
  # Throttle spam: at most 5 reviews per visitor per hour.
  rate_limit to: 5, within: 1.hour, only: :create,
             with: -> { redirect_to product_path(@product, anchor: "reviews"), alert: t("mood.reviews.slow_down") }

  # "Write a review": signed-out visitors sign in first, then come straight
  # back to this product with the review form open.
  def new
    destination = product_path(@product, review: 1, anchor: "write-review")
    if spree_current_user
      redirect_to destination
    else
      session["spree_user_return_to"] = destination
      redirect_to login_path, notice: t("mood.reviews.sign_in_first")
    end
  end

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
