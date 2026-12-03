# frozen_string_literal: true

# Search engine and social/AI preview tags: description, canonical URL,
# robots, Open Graph / Twitter cards and schema.org JSON-LD.
#
# Pages can set:
#   content_for :description, "..."        # meta description
#   content_for :og_image, absolute_url    # share image
#   @og_type = "product"
#   @noindex = true                        # keep a page out of search results
module SeoHelper
  DESCRIPTION_LENGTH = 160
  # Listing filters that make a page worth its own search result (one value).
  INDEXABLE_FILTERS = %w[type mood].freeze

  # https://<APP_HOST> in production; the request's own host otherwise.
  def site_url
    host = ENV["APP_HOST"].presence
    host ? "https://#{host}" : request.base_url
  end

  def absolute_url(path)
    path.to_s.start_with?("http") ? path.to_s : "#{site_url}#{path}"
  end

  # The page's own URL, without tracking or sorting parameters. Single
  # Type / Mood filter pages keep their parameter (they are landing pages).
  def canonical_url
    path = request.path.delete_suffix(".#{params[:format]}").presence || "/"
    path = path.delete_suffix("/") unless path == "/"
    query = INDEXABLE_FILTERS.filter_map do |name|
      value = params[name].to_s
      [ name, value ] if value.present? && !value.include?(",")
    end
    query << [ "page", params[:page].to_i ] if params[:page].to_i > 1
    query.any? ? "#{site_url}#{path}?#{query.to_h.to_query}" : "#{site_url}#{path}"
  end

  def page_description
    text = content_for(:description).presence || meta_data[:description].presence || t("mood.seo.description")
    truncate(strip_tags(text.to_s).squish, length: DESCRIPTION_LENGTH, separator: " ", escape: false)
  end

  # Search results (keywords, price filters), multi-filter combinations and
  # non-production sites stay out of the index (staging must never compete
  # with the real store).
  def noindex_page?
    @noindex == true || SeoHelper.noindex_site? || params[:keywords].present? || params[:search].present? ||
      INDEXABLE_FILTERS.any? { |name| params[name].to_s.include?(",") }
  end

  def self.noindex_site?
    ENV["SEARCH_NOINDEX"] == "true"
  end

  def og_image_url
    content_for(:og_image).presence || absolute_url(image_path("quiz-bundle-1792.jpg"))
  end

  # Stock is held on the size/flavour variants (the master is only a template)
  # when a product has any.
  def product_in_stock?(product)
    variants = product.variants.any? ? product.variants : [ product.master ]
    variants.any?(&:in_stock?)
  end

  # <script type="application/ld+json">, safe to embed (escapes "</script>").
  def json_ld(data)
    tag.script(ERB::Util.json_escape(data.to_json).html_safe, type: "application/ld+json") # rubocop:disable Rails/OutputSafety
  end

  def organization_json_ld
    {
      "@context" => "https://schema.org",
      "@graph" => [
        { "@type" => "Organization", "@id" => "#{site_url}/#organization", "name" => current_store.name,
          "url" => "#{site_url}/", "logo" => absolute_url("/icon.png") },
        { "@type" => "WebSite", "@id" => "#{site_url}/#website", "name" => current_store.name, "url" => "#{site_url}/",
          "publisher" => { "@id" => "#{site_url}/#organization" },
          "potentialAction" => { "@type" => "SearchAction",
                                 "target" => "#{site_url}/products?keywords={search_term_string}",
                                 "query-input" => "required name=search_term_string" } }
      ]
    }
  end

  def product_json_ld(product)
    price = product.master.default_price
    rating = Mood::ProductRating.new(product)
    images = product.gallery.images.first(4).map { |image| absolute_url(image.url(:large)) }
    data = {
      "@context" => "https://schema.org", "@type" => "Product",
      "name" => product.name, "url" => absolute_url(main_app.product_path(product)),
      "description" => CGI.unescapeHTML(strip_tags(product.description.to_s)).squish.presence,
      "sku" => product.sku.presence, "image" => images.presence,
      "brand" => { "@type" => "Brand", "name" => current_store.name }
    }
    if price&.amount
      data["offers"] = {
        "@type" => "Offer", "price" => format("%.2f", price.amount), "priceCurrency" => price.currency,
        "availability" => "https://schema.org/#{product_in_stock?(product) ? 'InStock' : 'OutOfStock'}",
        "url" => data["url"], "itemCondition" => "https://schema.org/NewCondition"
      }
    end
    if rating.count.positive?
      data["aggregateRating"] = { "@type" => "AggregateRating", "ratingValue" => rating.average.round(1),
                                  "reviewCount" => rating.count, "bestRating" => 5, "worstRating" => 1 }
    end
    data.compact
  end
end
