# frozen_string_literal: true

# One upload of a Matrixify product export, imported in the background by
# CatalogImportJob. The file itself is kept in Active Storage (never in git).
class CatalogImport < ApplicationRecord
  STATUSES = %w[pending running done failed].freeze

  has_one_attached :file
  belongs_to :user, class_name: Spree::UserClassHandle.new, optional: true

  validates :status, inclusion: { in: STATUSES }
  validates :file, presence: true
  validate :file_is_spreadsheet

  def finished?
    %w[done failed].include?(status)
  end

  def append_log(line)
    self.log = [ log, "#{Time.current.strftime('%H:%M:%S')} #{line}" ].compact.join("\n")
    save!
  end

  private

  def file_is_spreadsheet
    return unless file.attached?

    ext = File.extname(file.filename.to_s).downcase
    errors.add(:file, "must be a .xlsx or .csv Matrixify export") unless %w[.xlsx .csv].include?(ext)
  end
end
