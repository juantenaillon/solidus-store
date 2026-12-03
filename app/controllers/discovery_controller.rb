# frozen_string_literal: true

# Files that tell search engines and AI agents what the store has:
# /robots.txt, /sitemap.xml and /llms.txt (a plain Markdown summary of the
# catalog for AI assistants, see https://llmstxt.org).
#
# Not behind the age gate (crawlers fetch them directly; they hold no more than
# the pages they point to). On a non-production site (SEARCH_NOINDEX=true)
# robots.txt shuts every crawler out.
class DiscoveryController < ApplicationController
  include Spree::Core::ControllerHelpers::Store
  helper SeoHelper

  CACHE_FOR = 1.hour

  def robots
    expires_in CACHE_FOR, public: true
    render formats: :text
  end

  def sitemap
    expires_in CACHE_FOR, public: true
    @catalog = catalog
    render formats: :xml
  end

  def llms
    expires_in CACHE_FOR, public: true
    @catalog = catalog
    render formats: :text, content_type: "text/markdown"
  end

  private

  Catalog = Struct.new(:types, :moods, :taxons, :products, keyword_init: true)

  def catalog
    Catalog.new(
      types: Mood::ProductTypes.new.all,
      moods: Spree::Taxonomy.find_by(name: "Moods")&.root&.children.to_a || [],
      taxons: Spree::Taxon.where.not(parent_id: nil)
                         .where.not(taxonomy_id: Spree::Taxonomy.where(name: "Moods").select(:id)).order(:lft),
      products: Spree::Product.available
                              .where(id: Spree::Variant.where(is_master: true).joins(:prices).select(:product_id))
                              .includes(:taxons, master: :prices).order(:name)
    )
  end
end
