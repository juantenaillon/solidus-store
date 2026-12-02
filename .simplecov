# frozen_string_literal: true

# Test coverage. Runs in CI (and locally with COVERAGE=1). CI fails if
# coverage drops below these floors; raise them as coverage improves, never
# lower them to make a build pass.
SimpleCov.start "rails" do
  enable_coverage :branch
  primary_coverage :line

  add_filter %w[/spec/ /config/ /db/ /vendor/ /bin/]

  add_group "Mood", %r{app/(models|services)/mood|app/helpers/mood|app/controllers/(admin/|reviews|subscriptions|ship_states|age_checks|concerns/)|app/jobs|app/models/catalog_import}
  add_group "Storefront", %r{app/(controllers|components|helpers|views)}

  # Floors set on 2026-12-02 from 97.6% line / 85.9% branch coverage.
  minimum_coverage line: 97, branch: 85
end
