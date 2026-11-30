# frozen_string_literal: true

require "solidus_storefront_spec_helper"

RSpec.describe CatalogImport do
  def import(status:, updated_at:)
    record = described_class.new(status: status)
    record.file.attach(io: StringIO.new("Handle\n"), filename: "export.csv")
    record.save!
    record.update_columns(updated_at: updated_at)
    record
  end

  it "reports a running import with no progress for 10 minutes as interrupted" do
    stuck = import(status: "running", updated_at: 11.minutes.ago)

    expect(stuck).to be_interrupted
    expect(stuck).to be_finished
    expect(stuck.display_status).to start_with("interrupted")
  end

  it "keeps a running import with recent progress as running" do
    active = import(status: "running", updated_at: 1.minute.ago)

    expect(active).not_to be_interrupted
    expect(active.display_status).to eq("running")
  end

  it "never reports a finished import as interrupted" do
    expect(import(status: "done", updated_at: 1.day.ago)).not_to be_interrupted
  end
end
