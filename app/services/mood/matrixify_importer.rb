# frozen_string_literal: true

require "csv"
require "net/http"

module Mood
  # Imports a Matrixify "Products" export (Shopify) into Solidus.
  #
  # - Only products that are Active and not in the "hide-from-site" collection.
  # - Safe to run again: products match on handle (slug), variants on SKU,
  #   images on file name. A second run updates instead of duplicating.
  # - Internal columns (cost, inventory item IDs, HS codes, ...) are never read.
  # - Images are only downloaded from Shopify's CDN.
  class MatrixifyImporter
    Result = Struct.new(:products_created, :products_updated, :products_skipped,
                        :variants, :images, :products_removed, :warnings, keyword_init: true)

    IMAGE_HOSTS = %w[cdn.shopify.com].freeze
    IMAGE_WIDTH = 1200
    HIGHLIGHT_TAGS = [ "New", "Bestseller", "Top Shelf", "Bundle", "Premium", "Economy", "Mushrooms", "Mindful" ].freeze
    MOOD_ALIASES = { "Sleep" => "Sleepy", "Classic High" => "Classic" }.freeze
    DEFAULT_OPTION = [ "Title", "Default Title" ].freeze

    MF = "Metafield: custom."
    PROPERTIES = {
      "Potency" => "#{MF}potency [single_line_text_field]",
      "Feeling" => "#{MF}short_feeling [single_line_text_field]",
      "Taste" => "#{MF}short_taste [single_line_text_field]",
      "Unit" => "#{MF}unit_of_measure [single_line_text_field]",
      "Certificate of analysis" => "#{MF}certificate_of_analysis [single_line_text_field]"
    }.freeze
    LIST_PROPERTIES = {
      "Compound" => "#{MF}compound [list.single_line_text_field]",
      "Allowed states" => "#{MF}allowed_states [list.single_line_text_field]"
    }.freeze
    MOODS_COLUMN = "#{MF}mood [list.single_line_text_field]"
    RATING_COLUMN = "Metafield: reviews.rating [rating]"
    RATING_COUNT_COLUMN = "Metafield: reviews.rating_count [number_integer]"
    SEO_TITLE_COLUMN = "Metafield: title_tag [string]"
    SEO_DESCRIPTION_COLUMN = "Metafield: description_tag [string]"

    # part/parts: import only one slice of the products (e.g. part 2 of 4), so a
    # large catalog can be loaded in several smaller runs on a small server.
    def initialize(path, remove_missing: false, part: nil, parts: nil, logger: ->(_line) { }, image_fetcher: nil)
      raise ArgumentError, "remove_missing needs the whole file, not one part" if remove_missing && part
      raise ArgumentError, "part must be between 1 and #{parts}" if part && !(1..parts.to_i).cover?(part)

      @path = path.to_s
      @remove_missing = remove_missing
      @part = part
      @parts = parts
      @logger = logger
      @image_fetcher = image_fetcher || method(:download_image)
      @result = Result.new(products_created: 0, products_updated: 0, products_skipped: 0,
                           variants: 0, images: 0, products_removed: 0, warnings: [])
    end

    def call
      groups = rows.group_by { |row| row["Handle"] }
      log "Read #{rows.size} rows, #{groups.size} products"
      importable, skipped = groups.partition { |_handle, product_rows| importable?(product_rows.first) }
      @result.products_skipped = skipped.size
      importable = slice_for_part(importable)
      imported = []

      importable.each do |handle, product_rows|
        top = product_rows.first
        ActiveRecord::Base.transaction { import_product(handle, top, product_rows) }
        imported << handle
        log "#{imported.size}. #{top["Title"]}"
        GC.start if (imported.size % 10).zero? # keep peak memory flat on small servers
      rescue StandardError => e
        warn "#{handle}: #{e.class}: #{e.message}"
      end

      remove_products_not_in(imported) if @remove_missing
      log "Done: #{@result.to_h.except(:warnings)}"
      @result
    end

    private

    # ---- reading ----------------------------------------------------------

    # Only these columns are kept. Matrixify exports ~280 columns; holding all
    # of them for every row costs ~230 MB, more than a 512 MB server can spare.
    def wanted_columns
      @wanted_columns ||= Set.new(
        [ "Handle", "Title", "Body HTML", "Type", "Tags", "Status", "Smart Collections",
          "Image Src", "Image Position", "Image Alt Text",
          "Option1 Name", "Option1 Value", "Option2 Name", "Option2 Value", "Option3 Name", "Option3 Value",
          "Variant SKU", "Variant Price", "Variant Position", "Variant Inventory Qty",
          SEO_TITLE_COLUMN, SEO_DESCRIPTION_COLUMN, MOODS_COLUMN, RATING_COLUMN, RATING_COUNT_COLUMN ] +
        PROPERTIES.values + LIST_PROPERTIES.values
      )
    end

    def rows
      @rows ||= File.extname(@path).casecmp?(".csv") ? csv_rows : xlsx_rows
    end

    def csv_rows
      CSV.foreach(@path, headers: true).filter_map do |record|
        row = record.to_h.slice(*wanted_columns).transform_values { |v| cell(v) }
        row if row["Handle"].present?
      end
    end

    # Streams the sheet row by row instead of loading it all into memory.
    def xlsx_rows
      book = Roo::Excelx.new(@path)
      book.default_sheet = "Products" if book.sheets.include?("Products")
      keep = nil
      rows = []
      book.each_row_streaming(pad_cells: true) do |cells|
        values = cells.map { |c| c&.value }
        if keep.nil?
          keep = values.each_with_index.filter_map { |h, i| [ h.to_s.strip, i ] if wanted_columns.include?(h.to_s.strip) }
          next
        end
        row = keep.to_h { |name, i| [ name, cell(values[i]) ] }
        rows << row if row["Handle"].present?
      end
      rows
    ensure
      book&.close
    end

    # xlsx gives numbers as floats ("16.0"); keep everything as clean strings.
    def cell(value)
      case value
      when Float then value == value.floor ? value.to_i.to_s : value.to_s
      when nil then ""
      else value.to_s.strip
      end
    end

    def importable?(top)
      top["Status"] == "Active" && !list(top["Smart Collections"]).include?("hide-from-site")
    end

    def list(value)
      return [] if value.blank?
      return JSON.parse(value).map(&:to_s) if value.start_with?("[")

      value.split(",").map(&:strip).compact_blank
    rescue JSON::ParserError
      []
    end

    def slice_for_part(importable)
      return importable unless @part

      size = (importable.size / @parts.to_f).ceil
      slice = importable.each_slice(size).to_a[@part - 1] || []
      log "Part #{@part} of #{@parts}: #{slice.size} of #{importable.size} products"
      slice
    end

    # ---- products ---------------------------------------------------------

    def import_product(handle, top, product_rows)
      product = Spree::Product.with_discarded.find_by(slug: handle)
      product&.undiscard if product&.discarded?
      created = product.nil?
      product ||= Spree::Product.new(slug: handle)

      variant_rows = product_rows.select { |r| r["Variant SKU"].present? || r["Variant Price"].present? }
      raise "no variants with a price" if variant_rows.empty?

      product.assign_attributes(
        name: top["Title"],
        description: clean_html(top["Body HTML"]),
        meta_title: top[SEO_TITLE_COLUMN].presence,
        meta_description: top[SEO_DESCRIPTION_COLUMN].presence,
        shipping_category: product.shipping_category || shipping_category,
        tax_category: product.tax_category || tax_category,
        available_on: product.available_on || Time.current,
        price: variant_rows.first["Variant Price"]
      )
      product.save!

      import_variants(product, handle, variant_rows)
      import_properties(product, top)
      import_taxons(product, top)
      import_images(product, handle, product_rows)

      created ? @result.products_created += 1 : @result.products_updated += 1
    end

    def clean_html(html)
      return "" if html.blank?

      Rails::Html::SafeListSanitizer.new.sanitize(
        html, tags: %w[p br strong b em i ul ol li a h2 h3 h4 span], attributes: %w[href]
      ).squish
    end

    # ---- variants & stock --------------------------------------------------

    def import_variants(product, handle, variant_rows)
      options = option_names(variant_rows)
      if options.empty?
        row = variant_rows.first
        assign_variant(product.master, handle, row)
        set_stock(product.master, row)
        return
      end

      product.option_types = options.map { |name| option_type(name) }
      product.save!
      variant_rows.each_with_index do |row, index|
        sku = unique_sku(row["Variant SKU"], handle, product)
        variant = product.variants.find_by(sku: sku) || product.variants.new
        variant.option_values = options.each_with_index.map do |name, i|
          option_value(option_type(name), row["Option#{i + 1} Value"])
        end
        variant.position = (row["Variant Position"].presence || index + 1).to_i
        assign_variant(variant, handle, row, sku)
        set_stock(variant, row)
      end
    end

    def option_names(variant_rows)
      first = variant_rows.first
      names = (1..3).map { |i| first["Option#{i} Name"] }.compact_blank
      return [] if variant_rows.size == 1 && [ first["Option1 Name"], first["Option1 Value"] ] == DEFAULT_OPTION

      names
    end

    def assign_variant(variant, handle, row, sku = nil)
      variant.sku = sku || unique_sku(row["Variant SKU"], handle, variant.product)
      variant.price = row["Variant Price"]
      variant.save!
      @result.variants += 1
    end

    # Shopify allows the same SKU on two products; Solidus does not.
    def unique_sku(sku, handle, product)
      return "" if sku.blank?

      taken = Spree::Variant.where(sku: sku).where.not(product_id: product.id).exists?
      return sku unless taken

      warn "#{handle}: SKU #{sku} is used by another product, saved as #{sku}-#{handle}"
      "#{sku}-#{handle}"
    end

    def set_stock(variant, row)
      count = [ row["Variant Inventory Qty"].to_i, 0 ].max
      item = variant.stock_items.find_or_create_by!(stock_location: stock_location)
      item.set_count_on_hand(count)
    end

    # ---- properties & taxons -------------------------------------------------

    def import_properties(product, top)
      PROPERTIES.each { |name, column| set_property(product, name, top[column]) }
      LIST_PROPERTIES.each { |name, column| set_property(product, name, list(top[column]).join(", ")) }
      rating = JSON.parse(top[RATING_COLUMN]).fetch("value").to_f.round(1) if top[RATING_COLUMN].present?
      set_property(product, "Rating", "#{rating} (#{top[RATING_COUNT_COLUMN].to_i} reviews)") if rating
    rescue JSON::ParserError
      nil
    end

    def set_property(product, name, value)
      product.set_property(name, value) if value.present?
    end

    def import_taxons(product, top)
      taxons = []
      taxons << taxon("Categories", top["Type"]) if top["Type"].present?
      list(top[MOODS_COLUMN]).each { |mood| taxons << taxon("Moods", MOOD_ALIASES.fetch(mood, mood)) }
      (list(top["Tags"]) & HIGHLIGHT_TAGS).each { |tag| taxons << taxon("Highlights", tag) }
      managed = taxonomies.values.map(&:id)
      product.taxons = product.taxons.reject { |t| managed.include?(t.taxonomy_id) } + taxons.uniq
    end

    def taxon(taxonomy_name, name)
      taxonomy = taxonomies[taxonomy_name]
      taxonomy.root.children.find_by(name: name) ||
        Spree::Taxon.create!(name: name, taxonomy: taxonomy, parent: taxonomy.root)
    end

    def taxonomies
      @taxonomies ||= [ "Categories", "Moods", "Highlights" ].each_with_index.to_h do |name, i|
        taxonomy = Spree::Taxonomy.find_or_create_by!(name: name)
        taxonomy.update!(position: i + 1) if taxonomy.position != i + 1
        [ name, taxonomy ]
      end
    end

    # ---- images --------------------------------------------------------------

    def import_images(product, handle, product_rows)
      image_rows = product_rows.select { |r| r["Image Src"].present? }
                               .sort_by { |r| r["Image Position"].to_i }
      existing = product.images.map { |image| image.attachment.filename.to_s }

      image_rows.each do |row|
        filename = File.basename(URI(row["Image Src"]).path)
        next if existing.include?(filename)

        io = @image_fetcher.call(row["Image Src"], filename)
        next unless io

        product.images.create!(attachment: stored_blob(io, filename),
                               alt: row["Image Alt Text"].presence || product.name)
        existing << filename
        @result.images += 1
      rescue StandardError => e
        warn "#{handle}: image #{filename} skipped (#{e.message})"
      end
    end

    # Uploads the image and marks it as already analyzed, so Active Storage does
    # not queue a background job that reopens every file just to read its size.
    # On a 512 MB server those jobs piling up during an import ran out of memory.
    def stored_blob(io, filename)
      ActiveStorage::Blob.create_and_upload!(
        io: io, filename: filename, identify: false,
        content_type: Marcel::MimeType.for(name: filename),
        metadata: { "identified" => true, "analyzed" => true }
      )
    ensure
      io.close if io.respond_to?(:close)
    end

    def download_image(url, filename)
      uri = URI(url)
      raise "image host #{uri.host} is not allowed" unless uri.is_a?(URI::HTTPS) && IMAGE_HOSTS.include?(uri.host)

      uri.query = URI.encode_www_form(URI.decode_www_form(uri.query.to_s).to_h.merge("width" => IMAGE_WIDTH))
      response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 10, read_timeout: 30) do |http|
        http.get(uri.request_uri)
      end
      raise "HTTP #{response.code}" unless response.is_a?(Net::HTTPSuccess)

      StringIO.new(response.body)
    end

    # ---- removal ---------------------------------------------------------------

    def remove_products_not_in(handles)
      Spree::Product.kept.where.not(slug: handles).find_each do |product|
        product.discard
        @result.products_removed += 1
      end
      taxonomies.each_value do |taxonomy|
        taxonomy.root.children.each do |taxon|
          taxon.destroy if taxon.products.kept.none?
        end
      end
      Spree::Taxonomy.where.not(id: taxonomies.values.map(&:id)).find_each do |taxonomy|
        taxonomy.destroy if taxonomy.taxons.none? { |t| t.products.kept.any? }
      end
      log "Removed #{@result.products_removed} products that are not in the file"
    end

    # ---- shared records & logging ---------------------------------------------

    def option_type(name)
      @option_types ||= {}
      @option_types[name] ||= Spree::OptionType.find_or_create_by!(name: name.parameterize) do |type|
        type.presentation = name
      end
    end

    def option_value(type, value)
      type.option_values.find_or_create_by!(name: value.to_s.parameterize.presence || value.to_s) do |option|
        option.presentation = value
      end
    end

    def stock_location
      @stock_location ||= Spree::StockLocation.order_default.first ||
                          Spree::StockLocation.create!(name: "Warehouse", backorderable_default: false)
    end

    def shipping_category
      @shipping_category ||= Spree::ShippingCategory.find_or_create_by!(name: "Default")
    end

    def tax_category
      @tax_category ||= Spree::TaxCategory.find_by(is_default: true) || Spree::TaxCategory.first
    end

    def warn(message)
      @result.warnings << message
      log "WARNING #{message}"
    end

    def log(message)
      @logger.call(message)
    end
  end
end
