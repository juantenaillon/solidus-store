# frozen_string_literal: true

module Mood
  # Customer-facing product types, grouped like mood.com's navigation. Each
  # group gathers one or more "Categories" taxons (the Shopify product types).
  # Categories not listed here become a type of their own, after these.
  class ProductTypes
    GROUPS = {
      "Gummies" => [ "Gummies" ],
      "Flower" => [ "Flower" ],
      "Pre-Rolls" => [ "Pre-Rolls" ],
      "Edibles" => [ "Treat", "Cookies", "Candies" ],
      "Drinks & Drops" => [ "Beverages", "Syrup", "Shot", "Tincture", "Gel Caps" ],
      "Concentrates" => [ "Concentrates" ],
      "Merch" => [ "Merch" ]
    }.freeze
    OTHER = "More products"

    Type = Struct.new(:name, :slug, :taxons, keyword_init: true)

    def initialize
      @categories = Spree::Taxonomy.find_by(name: "Categories")&.root&.children.to_a
    end

    # Types that exist in this catalog, in display order.
    def all
      @all ||= begin
        by_name = @categories.index_by(&:name)
        known = GROUPS.filter_map do |name, members|
          taxons = members.filter_map { |member| by_name[member] }
          Type.new(name: name, slug: name.parameterize, taxons: taxons) if taxons.any?
        end
        grouped = GROUPS.values.flatten
        extra = @categories.reject { |taxon| grouped.include?(taxon.name) }
                           .map { |taxon| Type.new(name: taxon.name, slug: taxon.name.parameterize, taxons: [ taxon ]) }
        known + extra
      end
    end

    def find_all(slugs)
      all.select { |type| slugs.include?(type.slug) }
    end

    # [[type, products], ...] in display order, skipping empty types.
    # Products without a category go last, under "More products".
    def group(products)
      taxon_to_type = all.flat_map { |type| type.taxons.flat_map { |t| t.self_and_descendants.map { |d| [ d.id, type ] } } }.to_h
      buckets = Hash.new { |hash, key| hash[key] = [] }
      products.each do |product|
        type = product.taxons.map { |taxon| taxon_to_type[taxon.id] }.compact.min_by { |t| all.index(t) }
        buckets[type] << product
      end
      groups = all.filter_map { |type| [ type, buckets[type] ] if buckets.key?(type) }
      groups << [ Type.new(name: OTHER, slug: "more", taxons: []), buckets[nil] ] if buckets.key?(nil)
      groups
    end
  end
end
