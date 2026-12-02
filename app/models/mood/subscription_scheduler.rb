# frozen_string_literal: true

module Mood
  # Runs due subscription renewals every hour inside the web process, so no
  # separate worker or cron service is needed. A Postgres advisory lock makes
  # sure only one process renews at a time.
  module SubscriptionScheduler
    LOCK_KEY = 72_427_001
    EVERY = 1.hour
    FIRST_RUN_AFTER = 5.minutes

    module_function

    def start
      return if @task

      @task = Concurrent::TimerTask.new(execution_interval: EVERY.to_i) { run_once }
      Concurrent::ScheduledTask.execute(FIRST_RUN_AFTER.to_i) { @task.execute; run_once }
    end

    def run_once
      Rails.application.executor.wrap do
        ActiveRecord::Base.connection_pool.with_connection do |connection|
          locked = connection.select_value("SELECT pg_try_advisory_lock(#{LOCK_KEY})")
          next unless locked

          begin
            SubscriptionRenewal.run_due
          ensure
            connection.select_value("SELECT pg_advisory_unlock(#{LOCK_KEY})")
          end
        end
      end
    rescue StandardError => e
      Rails.logger.error("[subscriptions] scheduler failed: #{e.class}: #{e.message}")
    end
  end
end
