# frozen_string_literal: true

module Mood
  # Data for the "shop by need" homepage and the header navigation.
  # Everything is built from the Moods / Categories / Highlights taxonomies the
  # catalog import creates; each section is empty (and hidden) when they don't exist.
  #
  # Working out the tiles takes a few dozen queries, so the result (plain IDs and
  # labels) is cached until the catalog changes, per delivery state. Records are
  # then loaded back in a handful of batched queries.
  class Storefront
    # Mood taxon name => tile headline, in display order. Mirrors mood.com.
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
    NEED_COUNT = 6
    # "Explore our products" tiles, in display order: tile label => the
    # "Categories" taxons (Shopify product types) it covers.
    FORMATS = {
      "Gummies" => %w[Gummies],
      "Flower" => %w[Flower],
      "Pre-Rolls" => %w[Pre-Rolls],
      "Beverages" => %w[Beverages],
      "Treats" => %w[Treat Candies],
      "Concentrates" => %w[Concentrates],
      "Merch" => %w[Merch]
    }.freeze
    NAV_CATEGORY_COUNT = 5
    BESTSELLER_COUNT = 8
    BUNDLE_COUNT = 4
    CACHE_FOR = 1.hour

    # Lifestyle photo for a mood tile, in two widths: { 480 => url_or_asset, 960 => ... }.
    # An image uploaded on the taxon (admin: Taxonomies > Moods > edit > Icon)
    # wins over the built-in photo in app/assets/images/moods/<slug>-<width>.webp.
    PHOTO_WIDTHS = { 360 => :tile_xs, 480 => :tile_sm, 960 => :tile }.freeze
    # Where the faces are in each built-in photo (CSS object-position), so the
    # wide tile crops keep them in frame. Uploaded photos use PHOTO_FOCUS_DEFAULT.
    PHOTO_FOCUS = {
      "sleepy" => "30% 25%",
      "soothing" => "50% 0%",
      "chill" => "50% 0%",
      "energized" => "50% 5%",
      "happy" => "50% 25%",
      "aroused" => "50% 15%"
    }.freeze
    PHOTO_FOCUS_DEFAULT = "50% 20%"

    # type_slug: set when a tile covers several categories; it then links to
    # that product type's page (/products?type=...) instead of one taxon.
    Tile = Struct.new(:taxon, :label, :image, :type_slug, keyword_init: true) do
      def photo_focus
        taxon.icon.attached? ? PHOTO_FOCUS_DEFAULT : PHOTO_FOCUS.fetch(taxon.permalink.split("/").last, PHOTO_FOCUS_DEFAULT)
      end

      def photo
        return PHOTO_WIDTHS.transform_values { |style| taxon.icon.url(style) } if taxon.icon.attached?

        slug = taxon.permalink.split("/").last
        assets = PHOTO_WIDTHS.keys.to_h { |width| [ width, "moods/#{slug}-#{width}.webp" ] }
        assets if assets.values.all? { |path| Rails.root.join("app/assets/images", path).exist? }
      end
    end

    def initialize(pricing_options:, ship_state: nil)
      @pricing_options = pricing_options
      @ship_state = ship_state.presence&.upcase
    end

    def needs
      tiles(:needs)
    end

    def categories
      tiles(:categories)
    end

    def bestsellers
      products(:bestsellers)
    end

    def bundles
      products(:bundles)
    end

    # Where "See all" goes for each row: the Highlights taxon (nil if the row
    # fell back to newest products).
    def bestsellers_taxon
      taxa[snapshot[:bestseller_taxon_id]] if snapshot[:bestsellers_highlighted]
    end

    def bundles_taxon
      taxa[snapshot[:bundle_taxon_id]]
    end

    def nav_links
      links = tiles(:categories).first(NAV_CATEGORY_COUNT)
      bundle = taxa[snapshot[:bundle_taxon_id]]
      links << Tile.new(taxon: bundle, label: "Bundles") if bundle
      links
    end

    # Changes whenever products, taxons, properties or images change.
    def self.catalog_version
      [ Spree::Product, Spree::Taxon, Spree::ProductProperty, Spree::Asset, Spree::Classification ]
        .map { |model| model.maximum(:updated_at).to_f }
        .push(Spree::Product.count)
        .join("-")
    end

    private

    # ---- cached plain data -------------------------------------------------

    def snapshot
      @snapshot ||= Rails.cache.fetch([ "mood-storefront/v3", self.class.catalog_version, @ship_state ],
                                      expires_in: CACHE_FOR) { build_snapshot }
    end

    def build_snapshot
      moods = taxonomy_children("Moods").index_by(&:name)
      need_tiles = NEEDS.filter_map { |name, label| tile_data(moods[name], label) if moods[name] }.first(NEED_COUNT)

      categories = taxonomy_children("Categories").index_by(&:name)
      category_tiles = FORMATS.filter_map do |label, names|
        taxons = names.filter_map { |name| categories[name] }
        format_tile_data(taxons, label) if taxons.any?
      end

      bestsellers = highlighted_ids("Bestseller", BESTSELLER_COUNT)
      {
        needs: need_tiles,
        categories: category_tiles,
        bestsellers: bestsellers.presence || newest_ids(BESTSELLER_COUNT),
        bestsellers_highlighted: bestsellers.any?,
        bestseller_taxon_id: highlight_taxon("Bestseller")&.id,
        bundles: highlighted_ids("Bundle", BUNDLE_COUNT),
        bundle_taxon_id: highlight_taxon("Bundle")&.id
      }
    end

    def format_tile_data(taxons, label)
      return tile_data(taxons.first, label) if taxons.one?

      image_id = first_image_id(available(Spree::Product.in_taxons(*taxons)))
      type = ProductTypes.new.all.find { |t| (taxons - t.taxons).empty? }
      { taxon_id: taxons.first.id, label: label, image_id: image_id, type_slug: type&.slug } if image_id
    end

    def tile_data(taxon, label)
      image_id = first_image_id(available(Spree::Product.in_taxon(taxon)))
      { taxon_id: taxon.id, label: label, image_id: image_id } if image_id
    end

    def highlighted_ids(name, limit)
      taxon = highlight_taxon(name)
      taxon ? with_images(available(Spree::Product.in_taxon(taxon))).limit(limit).pluck(:id) : []
    end

    def newest_ids(limit)
      with_images(available(Spree::Product.all)).order(created_at: :desc).limit(limit).pluck(:id)
    end

    def first_image_id(scope)
      Spree::Image.where(viewable_type: "Spree::Variant", viewable_id: Spree::Variant.where(product_id: scope.select(:id)).select(:id))
        .order(:viewable_id, :position).pick(:id)
    end

    def available(scope)
      StateAvailability.filter(scope.available, @ship_state)
    end

    def with_images(scope)
      scope.where(id: Spree::Product.joins(variants_including_master: :images).select(:id))
    end

    def highlight_taxon(name)
      taxonomy_children("Highlights").find { |taxon| taxon.name == name }
    end

    def taxonomy_children(name)
      @children ||= {}
      @children[name] ||= Spree::Taxonomy.find_by(name: name)&.root&.children.to_a
    end

    # ---- records, loaded in batches ------------------------------------------

    def tiles(key)
      @tiles ||= {}
      @tiles[key] ||= snapshot[key].filter_map do |data|
        taxon = taxa[data[:taxon_id]]
        image = images[data[:image_id]]
        Tile.new(taxon: taxon, label: data[:label], image: image, type_slug: data[:type_slug]) if taxon && image
      end
    end

    def taxa
      @taxa ||= begin
        ids = (snapshot[:needs] + snapshot[:categories]).map { |d| d[:taxon_id] } +
              [ snapshot[:bundle_taxon_id], snapshot[:bestseller_taxon_id] ]
        Spree::Taxon.where(id: ids.compact).includes(icon_attachment: :blob).index_by(&:id)
      end
    end

    def images
      @images ||= Spree::Image.where(id: (snapshot[:needs] + snapshot[:categories]).map { |d| d[:image_id] })
                              .includes(attachment_attachment: :blob).index_by(&:id)
    end

    def products(key)
      @products ||= begin
        ids = (snapshot[:bestsellers] + snapshot[:bundles]).uniq
        Spree::Product.where(id: ids)
          .includes(:variants, :taxons, master: [ :prices, { images: { attachment_attachment: :blob } } ],
                               variant_images: { attachment_attachment: :blob },
                               product_properties: :property)
          .then { |products| ProductRating.preload(products) }
          .index_by(&:id)
      end
      snapshot[key].filter_map { |id| @products[id] }
    end
  end
end
