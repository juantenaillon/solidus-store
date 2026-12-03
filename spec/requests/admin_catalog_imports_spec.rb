# frozen_string_literal: true

require "solidus_storefront_spec_helper"

RSpec.describe "Admin catalog imports", type: :request do
  around do |example|
    adapter = ActiveJob::Base.queue_adapter
    ActiveJob::Base.queue_adapter = :test
    example.run
  ensure
    ActiveJob::Base.queue_adapter = adapter
  end

  let(:file) { fixture_file_upload("matrixify_products.csv", "text/csv") }

  before { create(:store) }


  context "as a customer" do
    let(:user) { create(:user) }

    before { sign_in(user) }

    it "cannot see or start imports" do
      get "/admin/catalog_imports"
      expect(response).not_to have_http_status(:ok)

      expect { post "/admin/catalog_imports", params: { catalog_import: { file: file } } }
        .not_to change(CatalogImport, :count)
    end
  end

  context "as an admin" do
    let(:admin) { create(:admin_user) }

    before { sign_in(admin) }

    it "uploads the file and queues the import" do
      get "/admin/catalog_imports"
      expect(response).to have_http_status(:ok)

      expect { post "/admin/catalog_imports", params: { catalog_import: { file: file, remove_missing: "1" } } }
        .to have_enqueued_job(CatalogImportJob)
      import = CatalogImport.last
      expect(import).to have_attributes(status: "pending", remove_missing: true, user: admin)
      expect(response).to redirect_to("/admin/catalog_imports/#{import.id}")
    end

    it "queues one part of the file" do
      expect { post "/admin/catalog_imports", params: { catalog_import: { file: file, part: "2" } } }
        .to have_enqueued_job(CatalogImportJob)
      expect(CatalogImport.last).to have_attributes(part: 2, remove_missing: false)
    end

    it "won't combine one part with removing missing products" do
      expect { post "/admin/catalog_imports", params: { catalog_import: { file: file, part: "1", remove_missing: "1" } } }
        .not_to change(CatalogImport, :count)
      expect(response.body).to include("only works with the whole file")
    end

    it "rejects files that are not spreadsheets" do
      txt = Rack::Test::UploadedFile.new(StringIO.new("just some notes"), "text/plain", original_filename: "notes.txt")

      expect { post "/admin/catalog_imports", params: { catalog_import: { file: txt } } }
        .not_to change(CatalogImport, :count)
      expect(response).to have_http_status(:unprocessable_entity)
    end
  end
end
