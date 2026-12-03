# frozen_string_literal: true

module Mood
  # The quick facts a product card shows: the moods it brings on (from the
  # "Moods" taxonomy), a simple potency level, and the star rating.
  # Uses preloaded taxons / product_properties when the caller loaded them.
  class CardFacts
    MOOD_LIMIT = 2

    # Imported "Potency" values => level 1-3. Several values ("Low, Medium, High")
    # mean the product comes in different strengths: shown as a range.
    LEVELS = { "low" => 1, "mild" => 1, "medium" => 2, "mid" => 2, "high" => 3 }.freeze
    LABELS = { 1 => "Low", 2 => "Mid", 3 => "Strong" }.freeze

    # level: the strongest level (drives the meter); min: the weakest it comes in.
    Potency = Struct.new(:label, :level, :min, keyword_init: true) do
      def covers?(wanted) = (min..level).cover?(wanted)
    end

    def initialize(product)
      @product = product
    end

    def moods
      @moods ||= begin
        taxonomy_id = Spree::Taxonomy.where(name: "Moods").pick(:id)
        # In the taxonomy's own order (as arranged in admin): the database
        # returns a product's taxons in no fixed order.
        if taxonomy_id
          @product.taxons.select { |t| t.taxonomy_id == taxonomy_id && !t.root? }
                  .sort_by { |t| [ t.lft.to_i, t.name ] }.map(&:name).first(MOOD_LIMIT)
        else
          []
        end
      end
    end

    # nil when the product has no (recognisable) potency.
    def potency
      return @potency if defined?(@potency)

      levels = property("Potency").to_s.split(",").filter_map { |value| LEVELS[value.strip.downcase] }.uniq.sort
      @potency =
        if levels.empty? then nil
        elsif levels.size == 1 then Potency.new(label: LABELS[levels.first], level: levels.first, min: levels.first)
        else Potency.new(label: "#{LABELS[levels.first]}–#{LABELS[levels.last]}", level: levels.last, min: levels.first)
        end
    end

    def rating
      @rating ||= ProductRating.new(@product)
    end

    private

    def property(name)
      if @product.association(:product_properties).loaded?
        @product.product_properties.find { |pp| pp.property&.name == name }&.value
      else
        @product.property(name)
      end
    end
  end
end
