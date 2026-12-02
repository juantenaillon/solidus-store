# frozen_string_literal: true

require "solidus_storefront_spec_helper"

RSpec.describe Mood::SubscriptionScheduler do
  after { described_class.instance_variable_set(:@task, nil) }

  describe ".run_once" do
    it "renews due subscriptions while holding the lock, then releases it" do
      expect(Mood::SubscriptionRenewal).to receive(:run_due) do
        held = ActiveRecord::Base.connection.select_value(
          "SELECT count(*) FROM pg_locks WHERE locktype = 'advisory' AND objid = #{described_class::LOCK_KEY}"
        )
        expect(held).to eq(1)
      end

      described_class.run_once

      held = ActiveRecord::Base.connection.select_value(
        "SELECT count(*) FROM pg_locks WHERE locktype = 'advisory' AND objid = #{described_class::LOCK_KEY}"
      )
      expect(held).to eq(0)
    end

    it "skips when another process already holds the lock" do
      config = ActiveRecord::Base.connection_db_config.configuration_hash
      other = PG.connect(dbname: config[:database], host: config[:host], port: config[:port],
                         user: config[:username], password: config[:password])
      other.exec("SELECT pg_advisory_lock(#{described_class::LOCK_KEY})")

      expect(Mood::SubscriptionRenewal).not_to receive(:run_due)
      described_class.run_once
    ensure
      other&.exec("SELECT pg_advisory_unlock(#{described_class::LOCK_KEY})")
      other&.close
    end

    it "logs an error instead of crashing the web process" do
      allow(Mood::SubscriptionRenewal).to receive(:run_due).and_raise(RuntimeError, "boom")
      expect(Rails.logger).to receive(:error).with(/scheduler failed: RuntimeError: boom/)

      expect { described_class.run_once }.not_to raise_error
    end
  end

  describe ".start" do
    it "schedules the hourly timer only once" do
      timer = instance_double(Concurrent::TimerTask, execute: true)
      expect(Concurrent::TimerTask).to receive(:new).with(execution_interval: 3600).once.and_return(timer)
      expect(Concurrent::ScheduledTask).to receive(:execute).with(300).once

      described_class.start
      described_class.start
    end
  end
end
