# frozen_string_literal: true

module Mood
  # Data for the "shop by need" homepage and the header navigation.
  # Everything is built from the Moods / Categories / Highlights taxonomies the
  # catalog import creates; each section is empty (and hidden) when they don't exist.
  class Storefront
    # Mood taxon name => [tile headline, order]. Mirrors mood.com's "need" tiles.
    NEEDS = {
      "Sleepy" => "Better Sleep",
      "Soothing" => "Relief from Aches",
      "Chill" => "Chill Out",
      "Energized" => "Get Energized",
      "Happy" => "Feel Happy",
      "Aroused" => "Better Sex",
      "Focused" => "Stay Focused",
      "Social" => "Be Social",
      "Creative" => "Get Creative"
    }.freeze
    NAV_CATEGORY_COUNT = 5

    Tile = Struct.new(:taxon, :label, :product, keyword_init: true)

    def initialize(pricing_options:, ship_state: nil)
      @pricing_options = pricing_options
      @ship_state = ship_state
    end

    def needs(limit: 6)
      moods = taxonomy_children("Moods").index_by(&:name)
      NEEDS.filter_map { |name, label| tile(moods[name], label) if moods[name] }.first(limit)
    end

    def categories(limit: 8)
      taxonomy_children("Categories")
        .sort_by { |taxon| -products_in(taxon).count }
        .filter_map { |taxon| tile(taxon, taxon.name) }
        .first(limit)
    end

    def bestsellers(limit: 8)
      highlighted("Bestseller", limit).presence ||
        with_images(StateAvailability.filter(Spree::Product.available.order(created_at: :desc), @ship_state)).limit(limit).to_a
    end

    def bundles(limit: 4)
      highlighted("Bundle", limit)
    end

    def nav_links
      links = categories(limit: NAV_CATEGORY_COUNT).map { |tile| [ tile.label, tile.taxon ] }
      bundle = highlight_taxon("Bundle")
      links << [ "Bundles", bundle ] if bundle
      links
    end

    private

    def tile(taxon, label)
      product = with_images(products_in(taxon)).first
      Tile.new(taxon: taxon, label: label, product: product) if product
    end

    def highlighted(name, limit)
      taxon = highlight_taxon(name)
      taxon ? with_images(products_in(taxon)).limit(limit).to_a : []
    end

    def highlight_taxon(name)
      taxonomy_children("Highlights").find { |taxon| taxon.name == name }
    end

    def products_in(taxon)
      StateAvailability.filter(Spree::Product.available.in_taxon(taxon), @ship_state)
    end

    # Products that have at least one image, with what the cards need preloaded.
    def with_images(scope)
      with_image = Spree::Product.joins(variants_including_master: :images).select(:id)
      scope.where(id: with_image).includes(:variant_images, master: %i[images prices])
    end

    def taxonomy_children(name)
      @children ||= {}
      @children[name] ||= Spree::Taxonomy.find_by(name: name)&.root&.children.to_a
    end
  end
end
