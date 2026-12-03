# frozen_string_literal: true

module Mood
  # "Find your product" quiz: three questions (goal, format, strength) and a
  # ranked list of products from the catalog that best match the answers.
  #
  # Answers are slugs: a Moods taxon (goal), a product type (format) and a
  # potency level (strength). "any" means no preference.
  class Quiz
    ANY = "any"
    RESULT_COUNT = 6
    EXCLUDED_FORMATS = [ "Merch" ].freeze
    # Goal wording for moods the homepage doesn't name.
    EXTRA_GOALS = { "Classic" => "A Classic High" }.freeze
    STRENGTHS = {
      "low" => { level: 1, label: "Gentle", hint: "New to THC, or want a light touch" },
      "mid" => { level: 2, label: "Balanced", hint: "Noticeable, but easy to manage" },
      "high" => { level: 3, label: "Strong", hint: "Experienced, looking for a stronger effect" }
    }.freeze

    # Points per matching answer. Goal matters most, then format, then strength.
    GOAL_POINTS = 4
    FORMAT_POINTS = 3
    STRENGTH_POINTS = 2
    NEAR_STRENGTH_POINTS = 1

    Option = Struct.new(:value, :label, :hint, keyword_init: true)
    Match = Struct.new(:product, :score, :reasons, :review_count, :goal_match, keyword_init: true)

    attr_reader :goal, :format, :strength

    def initialize(goal: nil, format: nil, strength: nil, ship_state: nil)
      @goal = goal.presence
      @format = format.presence
      @strength = strength.presence
      @ship_state = ship_state
    end

    # ---- questions -----------------------------------------------------------

    # Moods that exist in the catalog, worded as goals ("Better Sleep"), in the
    # homepage's order, then any other moods.
    def goal_options
      @goal_options ||= begin
        ordered = mood_taxons.sort_by { |taxon| Storefront::NEEDS.keys.index(taxon.name) || Storefront::NEEDS.size }
        ordered.map { |taxon| Option.new(value: slug(taxon), label: Storefront::NEEDS[taxon.name] || EXTRA_GOALS.fetch(taxon.name, taxon.name)) } +
          [ Option.new(value: ANY, label: "Just exploring") ]
      end
    end

    def format_options
      formats.map { |type| Option.new(value: type.slug, label: type.name) } +
        [ Option.new(value: ANY, label: "No preference") ]
    end

    def strength_options
      STRENGTHS.map { |value, info| Option.new(value: value, label: info[:label], hint: info[:hint]) } +
        [ Option.new(value: ANY, label: "Not sure") ]
    end

    def answered?
      [ goal, format, strength ].all?(&:present?)
    end

    # Labels of the visitor's answers, for the results headline.
    def summary
      [
        goal_options.find { |o| o.value == goal },
        format_options.find { |o| o.value == format },
        strength_options.find { |o| o.value == strength }
      ].compact.reject { |o| o.value == ANY }.map(&:label)
    end

    # ---- results -------------------------------------------------------------

    # Best matches first. Products must bring on the chosen goal; if none do,
    # anything matching another answer. With no preference at all: the
    # best-rated products.
    def recommendations(limit: RESULT_COUNT)
      matches = ProductRating.preload(candidates).map { |product| score(product) }
      if wanted_mood && matches.any?(&:goal_match)
        matches.select!(&:goal_match)
      elsif preferences.any?
        matches.select! { |m| m.score.positive? }
      end
      matches.sort_by { |m| [ -m.score, -m.review_count, m.product.name ] }.first(limit)
    end

    private

    def preferences
      [ wanted_mood, wanted_type, wanted_level ].compact
    end

    def score(product)
      facts = CardFacts.new(product)
      reasons = []
      points = 0
      goal_match = wanted_mood && product.taxons.any? { |t| t.id == wanted_mood.id }
      if goal_match
        points += GOAL_POINTS
        reasons << goal_options.find { |o| o.value == goal }.label
      end
      if wanted_type && product.taxons.any? { |t| wanted_type_taxon_ids.include?(t.id) }
        points += FORMAT_POINTS
        reasons << wanted_type.name
      end
      if wanted_level && (potency = facts.potency)
        if potency.covers?(wanted_level)
          points += STRENGTH_POINTS
          reasons << "#{potency.label} potency"
        elsif [ potency.min - wanted_level, wanted_level - potency.level ].max == 1
          points += NEAR_STRENGTH_POINTS
        end
      end
      Match.new(product: product, score: points, reasons: reasons, review_count: facts.rating.count,
                goal_match: goal_match.present?)
    end

    def candidates
      scope = StateAvailability.filter(Spree::Product.available, @ship_state)
      scope = scope.where(id: Spree::Product.in_taxons(*format_taxon_ids_for_scope).select(:id)) if format_taxon_ids_for_scope.any?
      scope.where(id: Spree::Variant.where(is_master: true).joins(:prices).select(:product_id))
           .includes(:taxons, product_properties: :property, variant_images: { attachment_attachment: :blob })
    end

    # Merch never shows up in the quiz.
    def format_taxon_ids_for_scope
      @format_taxon_ids_for_scope ||= formats.flat_map(&:taxons)
    end

    def wanted_mood
      return @wanted_mood if defined?(@wanted_mood)

      @wanted_mood = (mood_taxons.find { |taxon| slug(taxon) == goal } unless goal == ANY)
    end

    def wanted_type
      return @wanted_type if defined?(@wanted_type)

      @wanted_type = (formats.find { |type| type.slug == format } unless format == ANY)
    end

    def wanted_type_taxon_ids
      @wanted_type_taxon_ids ||= wanted_type.taxons.flat_map { |t| t.self_and_descendants.pluck(:id) }
    end

    def wanted_level
      STRENGTHS.dig(strength, :level)
    end

    def formats
      @formats ||= ProductTypes.new.all.reject { |type| EXCLUDED_FORMATS.include?(type.name) }
    end

    def mood_taxons
      @mood_taxons ||= Spree::Taxonomy.find_by(name: "Moods")&.root&.children.to_a
    end

    def slug(taxon)
      taxon.permalink.split("/").last
    end
  end
end
