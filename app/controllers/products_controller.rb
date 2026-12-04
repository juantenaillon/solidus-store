# frozen_string_literal: true

class ProductsController < StoreController
  before_action :load_product, only: :show
  before_action :load_taxon, only: :index

  helper "spree/products", "spree/taxons", "taxon_filters"

  respond_to :html
  age_gate_overlay :index, :show

  rescue_from Spree::Config.searcher_class::InvalidOptions do |error|
    raise ActionController::BadRequest.new, error.message
  end

  # Grouped by product type (one carousel per type), filtered by Type and Mood.
  # Within a group several choices mean "any of"; Type and Mood combine.
  ALL_PRODUCTS = 1000

  def index
    @searcher = build_searcher(params.merge(include_images: true, per_page: ALL_PRODUCTS, page: 1))
    @product_types = Mood::ProductTypes.new
    @moods = Spree::Taxonomy.find_by(name: "Moods")&.root&.children.to_a || []
    @selected_types = @product_types.find_all(filter_values(:type))
    @selected_moods = @moods.select { |mood| filter_values(:mood).include?(mood.permalink.split("/").last) }

    products = @searcher.retrieve_products
    products = within_taxons(products, @selected_types.flat_map(&:taxons)) if @selected_types.any?
    products = within_taxons(products, @selected_moods) if @selected_moods.any?
    # Everything a card shows, for every product at once (not one lookup per card).
    @products = Mood::ProductRating.preload(
      products.includes(:taxons, product_properties: :property, variant_images: { attachment_attachment: :blob })
    )
    @groups = @product_types.group(@products)
  end

  def show
    @variants = @product
      .variants_including_master
      .display_includes
      .with_prices(current_pricing_options)
      .includes([ :option_values, :images ])

    @product_properties = @product.product_properties.includes(:property)
    @taxon = Spree::Taxon.find(params[:taxon_id]) if params[:taxon_id]
    @similar_products = @product.similar_products
  end

  private

  def filter_values(name)
    params[name].to_s.split(",").map(&:strip).compact_blank
  end

  def within_taxons(products, taxons)
    products.where(id: Spree::Product.in_taxons(*taxons).select(:id))
  end

  def accurate_title
    if @product
      @product.meta_title.blank? ? @product.name : @product.meta_title
    elsif @selected_types&.one? && @selected_moods.none?
      @selected_types.first.name
    elsif @selected_moods&.one? && @selected_types.none?
      t("mood.seo.mood_title", mood: @selected_moods.first.name)
    else
      t("mood.seo.products_title")
    end
  end

  def load_product
    @products = if spree_current_user.try(:has_spree_role?, "admin")
      Spree::Product.with_discarded
    else
      Spree::Product.available
    end
    @product = @products.friendly.find(params[:id])

    # Redirects to the correct product URL if the requested slug does not match the current product's slug.
    # This ensures that outdated or ID URLs always resolve to the latest canonical URL.
    redirect_to @product, status: :moved_permanently if params[:id] != @product.slug
  end

  def load_taxon
    @taxon = Spree::Taxon.find(params[:taxon]) if params[:taxon].present?
  end
end
