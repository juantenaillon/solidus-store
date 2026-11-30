# frozen_string_literal: true

module Admin
  # Admin-only page to upload a Matrixify product export and import it.
  class CatalogImportsController < Spree::Admin::BaseController
    def index
      @catalog_imports = CatalogImport.order(created_at: :desc).limit(20)
      @catalog_import = CatalogImport.new
    end

    def show
      @catalog_import = CatalogImport.find(params[:id])
    end

    def create
      @catalog_import = CatalogImport.new(
        file: params.dig(:catalog_import, :file),
        remove_missing: params.dig(:catalog_import, :remove_missing) == "1",
        part: params.dig(:catalog_import, :part).presence&.to_i,
        user: spree_current_user
      )
      if @catalog_import.save
        CatalogImportJob.perform_later(@catalog_import)
        redirect_to admin_catalog_import_path(@catalog_import), notice: "Import started"
      else
        @catalog_imports = CatalogImport.order(created_at: :desc).limit(20)
        flash.now[:error] = @catalog_import.errors.full_messages.to_sentence
        render :index, status: :unprocessable_entity
      end
    end

    private

    def model_class
      CatalogImport
    end
  end
end
