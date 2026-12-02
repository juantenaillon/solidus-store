# frozen_string_literal: true

module Mood
  # The star rating shown for a product: the rating imported from Shopify
  # ("Rating" property, e.g. "4.6 (1507 reviews)") combined with approved
  # on-site reviews, weighted by how many reviews each has.
  class ProductRating
    IMPORTED = /\A\s*([\d.]+)\s*\((\d+)/

    attr_reader :imported_average, :imported_count, :site_count, :site_sum

    def initialize(product)
      if (match = product.property("Rating").to_s.match(IMPORTED))
        @imported_average = match[1].to_f
        @imported_count = match[2].to_i
      else
        @imported_average = 0.0
        @imported_count = 0
      end
      approved = Review.approved.where(product: product)
      @site_count = approved.count
      @site_sum = approved.sum(:rating)
    end

    def count
      imported_count + site_count
    end

    def average
      return 0.0 if count.zero?

      ((imported_average * imported_count + site_sum) / count).round(1)
    end

    def any?
      count.positive?
    end
  end
end
