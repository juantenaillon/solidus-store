# frozen_string_literal: true

namespace :mood do
  desc "Import a Matrixify product export: bin/rails 'mood:import[path/to/export.xlsx]' (PART=1..4 for one part, REMOVE_MISSING=1 to drop other products)"
  task :import, [ :path ] => :environment do |_task, args|
    abort "Usage: bin/rails 'mood:import[path/to/export.xlsx]'" if args[:path].blank?

    result = Mood::MatrixifyImporter.new(
      args[:path],
      remove_missing: ENV["REMOVE_MISSING"] == "1",
      part: ENV["PART"]&.to_i,
      parts: CatalogImport::PARTS,
      logger: ->(line) { puts line }
    ).call
    puts result.warnings.any? ? "#{result.warnings.size} warnings (see above)" : "No warnings"
  end
end
