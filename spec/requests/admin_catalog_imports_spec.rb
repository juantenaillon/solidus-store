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

  def log_in(user)
    post "/login", params: { spree_user: { email: user.email, password: "secret123" } }
  end

  context "as a customer" do
    let(:user) { create(:user, password: "secret123") }

    before { log_in(user) }

    it "cannot see or start imports" do
      get "/admin/catalog_imports"
      expect(response).not_to have_http_status(:ok)

      expect { post "/admin/catalog_imports", params: { catalog_import: { file: file } } }
        .not_to change(CatalogImport, :count)
    end
  end

  context "as an admin" do
    let(:admin) { create(:admin_user, password: "secret123") }

    before { log_in(admin) }

    it "uploads the file and queues the import" do
      get "/admin/catalog_imports"
      expect(response).to have_http_status(:ok)

      expect { post "/admin/catalog_imports", params: { catalog_import: { file: file, remove_missing: "1" } } }
        .to have_enqueued_job(CatalogImportJob)
      import = CatalogImport.last
      expect(import).to have_attributes(status: "pending", remove_missing: true, user: admin)
      expect(response).to redirect_to("/admin/catalog_imports/#{import.id}")
    end

    it "rejects files that are not spreadsheets" do
      txt = fixture_file_upload(Rails.root.join("public/robots.txt"), "text/plain")

      expect { post "/admin/catalog_imports", params: { catalog_import: { file: txt } } }
        .not_to change(CatalogImport, :count)
      expect(response).to have_http_status(:unprocessable_entity)
    end
  end
end
