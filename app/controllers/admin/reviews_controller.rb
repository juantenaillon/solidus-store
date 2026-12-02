# frozen_string_literal: true

module Admin
  # Approve or hide customer reviews before/after they appear on the store.
  class ReviewsController < Spree::Admin::BaseController
    before_action :load_review, only: %i[approve hide destroy]

    def index
      @status = params[:status] == "approved" ? "approved" : "pending"
      scope = @status == "approved" ? Mood::Review.approved : Mood::Review.pending
      @reviews = scope.includes(:product, :user).newest_first.limit(100)
      @pending_count = Mood::Review.pending.count
    end

    def approve
      @review.approve!
      redirect_back_or_to admin_reviews_path, notice: "Review approved; it now shows on the product page."
    end

    def hide
      @review.hide!
      redirect_back_or_to admin_reviews_path(status: "approved"), notice: "Review hidden from the store."
    end

    def destroy
      @review.destroy!
      redirect_back_or_to admin_reviews_path, notice: "Review deleted."
    end

    private

    def load_review
      @review = Mood::Review.find(params[:id])
    end

    def model_class
      Mood::Review
    end
  end
end
