# frozen_string_literal: true

# Approved on-site review count and rating sum for a product, as [count, sum].
# Mood::ProductRating.preload fills it for a whole list in one query, so
# product cards don't each query the reviews table.
module ProductReviewStats
  attr_writer :review_stats

  def review_stats
    @review_stats ||=
      if persisted?
        count, sum = Mood::Review.approved.where(product_id: id).pick(Arel.sql("COUNT(*)"), Arel.sql("COALESCE(SUM(rating), 0)"))
        [ count.to_i, sum.to_i ]
      else
        [ 0, 0 ]
      end
  end

  Spree::Product.prepend self
end
