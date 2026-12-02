# frozen_string_literal: true

namespace :mood do
  desc "Place renewal orders for subscriptions that are due today"
  task renew_subscriptions: :environment do
    puts Mood::SubscriptionRenewal.run_due(logger: Logger.new($stdout)).inspect
  end
end
