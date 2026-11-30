# frozen_string_literal: true

# One upload of a Matrixify product export, imported in the background by
# CatalogImportJob. The file itself is kept in Active Storage (never in git).
class CatalogImport < ApplicationRecord
  STATUSES = %w[pending running done failed].freeze
  PARTS = 4 # imports can load the file in this many parts, one at a time

  has_one_attached :file
  belongs_to :user, class_name: Spree::UserClassHandle.new, optional: true

  validates :status, inclusion: { in: STATUSES }
  validates :file, presence: true
  validate :file_is_spreadsheet
  validates :part, inclusion: { in: 1..PARTS }, allow_nil: true
  validate :remove_missing_needs_whole_file

  def scope_label
    part ? "Part #{part} of #{PARTS}" : "Whole file"
  end

  # A running import logs every product, so no log line for this long means the
  # process died (for example a restart or out-of-memory kill) mid-import.
  STALE_AFTER = 10.minutes

  def finished?
    %w[done failed].include?(status) || interrupted?
  end

  def interrupted?
    %w[pending running].include?(status) && updated_at < STALE_AFTER.ago
  end

  def display_status
    interrupted? ? "interrupted, start it again (it continues where it stopped)" : status
  end

  def append_log(line)
    self.log = [ log, "#{Time.current.strftime('%H:%M:%S')} #{line}" ].compact.join("\n")
    save!
  end

  private

  def remove_missing_needs_whole_file
    return unless remove_missing && part

    errors.add(:remove_missing, "only works with the whole file. Leave it unticked when importing one part")
  end

  def file_is_spreadsheet
    return unless file.attached?

    ext = File.extname(file.filename.to_s).downcase
    errors.add(:file, "must be a .xlsx or .csv Matrixify export") unless %w[.xlsx .csv].include?(ext)
  end
end
