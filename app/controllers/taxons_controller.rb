# frozen_string_literal: true

class TaxonsController < StoreController
  helper "spree/taxons", "spree/products", "taxon_filters"

  before_action :load_taxon, only: [ :show ]

  respond_to :html
  age_gate_overlay :show

  def show
    @searcher = build_searcher(params.merge(taxon: @taxon.id, include_images: true))
    @products = @searcher.retrieve_products
  end

  private

  def load_taxon
    @taxon = Spree::Taxon.friendly.find(params[:id])
    if (mood = mood_slug(@taxon))
      # Mood pages are the product listing filtered by that mood.
      redirect_to products_path(request.query_parameters.slice("keywords").merge(mood: mood)), status: :moved_permanently
    elsif params[:id] != @taxon.permalink
      redirect_to nested_taxons_path(@taxon), status: :moved_permanently
    end
  end

  # "sleepy" for Moods > Sleepy; nil for any other taxon.
  def mood_slug(taxon)
    taxon.permalink.split("/").last if taxon.depth == 1 && taxon.taxonomy.name == "Moods"
  end

  def accurate_title
    if @taxon
      @taxon.meta_title.presence || @taxon.name
    else
      super
    end
  end
end
