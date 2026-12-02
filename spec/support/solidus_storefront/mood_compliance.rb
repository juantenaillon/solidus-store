# frozen_string_literal: true

# The 21+ age gate, the checkout date-of-birth rule and subscribe-by-default
# apply to every storefront page and order. Most specs test other things, so
# they run with these switched off; specs tagged :age_gate / :age_check /
# :subscriptions turn them back on and cover them.
RSpec.configure do |config|
  config.around do |example|
    x = Rails.configuration.x
    previous = [ x.age_gate_enabled, x.age_check_at_checkout, x.subscriptions_enabled ]
    x.age_gate_enabled = example.metadata[:age_gate] == true
    x.age_check_at_checkout = example.metadata[:age_check] == true
    x.subscriptions_enabled = example.metadata[:subscriptions] == true
    example.run
  ensure
    x.age_gate_enabled, x.age_check_at_checkout, x.subscriptions_enabled = previous
  end
end
