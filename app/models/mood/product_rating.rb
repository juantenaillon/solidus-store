# frozen_string_literal: true

module Mood
  # The star rating shown for a product: the rating imported from Shopify
  # ("Rating" property, e.g. "4.6 (1507 reviews)") combined with approved
  # on-site reviews, weighted by how many reviews each has.
  class ProductRating
    IMPORTED = /\A\s*([\d.]+)\s*\((\d+)/

    attr_reader :imported_average, :imported_count, :site_count, :site_sum

    def initialize(product)
      if (match = imported_rating(product).to_s.match(IMPORTED))
        @imported_average = match[1].to_f
        @imported_count = match[2].to_i
      else
        @imported_average = 0.0
        @imported_count = 0
      end
      count, sum = product.persisted? ? Review.approved.where(product: product).pick(Arel.sql("COUNT(*)"), Arel.sql("COALESCE(SUM(rating), 0)")) : [ 0, 0 ]
      @site_count = count.to_i
      @site_sum = sum.to_i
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

    private

    # Reads preloaded product_properties when available (product cards).
    def imported_rating(product)
      if product.association(:product_properties).loaded?
        product.product_properties.find { |pp| pp.property&.name == "Rating" }&.value
      else
        product.property("Rating")
      end
    end
  end
end
