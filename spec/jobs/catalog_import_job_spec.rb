# frozen_string_literal: true

require "solidus_storefront_spec_helper"

RSpec.describe CatalogImportJob do
  let(:catalog_import) do
    CatalogImport.create!(file: Rack::Test::UploadedFile.new(file_fixture("matrixify_products.csv"), "text/csv"))
  end

  before { create(:stock_location) }

  it "imports the uploaded file and records the result" do
    allow_any_instance_of(Mood::MatrixifyImporter).to receive(:download_image) { StringIO.new(File.binread(Rails.root.join("public/icon.png"))) }

    described_class.perform_now(catalog_import)

    catalog_import.reload
    expect(catalog_import.status).to eq("done")
    expect(catalog_import.stats).to include("products_created" => 3, "products_skipped" => 2)
    expect(catalog_import.log).to include("Read 6 rows").and include("Done:")
    expect(catalog_import.started_at).to be_present
    expect(catalog_import.finished_at).to be_present
  end

  it "marks the import failed, logs why, and re-raises" do
    allow_any_instance_of(Mood::MatrixifyImporter).to receive(:call).and_raise(RuntimeError, "disk full")

    expect { described_class.perform_now(catalog_import) }.to raise_error("disk full")
    catalog_import.reload
    expect(catalog_import.status).to eq("failed")
    expect(catalog_import.log).to include("FAILED: RuntimeError: disk full")
  end

  it "passes the chosen part through to the importer" do
    catalog_import.update!(part: 2)
    expect(Mood::MatrixifyImporter).to receive(:new).with(anything, hash_including(part: 2, parts: CatalogImport::PARTS))
      .and_return(instance_double(Mood::MatrixifyImporter, call: Mood::MatrixifyImporter::Result.new(warnings: [])))

    described_class.perform_now(catalog_import)
    expect(catalog_import.reload.status).to eq("done")
  end
end
