# frozen_string_literal: true

class CatalogImportJob < ApplicationJob
  queue_as :default

  def perform(catalog_import)
    catalog_import.update!(status: "running", started_at: Time.current, log: nil)

    catalog_import.file.open do |file|
      result = Mood::MatrixifyImporter.new(
        file.path,
        remove_missing: catalog_import.remove_missing,
        part: catalog_import.part,
        parts: CatalogImport::PARTS,
        logger: ->(line) { catalog_import.append_log(line) }
      ).call
      catalog_import.update!(status: "done", stats: result.to_h, finished_at: Time.current)
    end
  rescue StandardError => e
    catalog_import.append_log("FAILED: #{e.class}: #{e.message}")
    catalog_import.update!(status: "failed", finished_at: Time.current)
    raise
  end
end
