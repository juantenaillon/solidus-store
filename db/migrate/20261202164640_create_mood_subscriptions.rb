class CreateMoodSubscriptions < ActiveRecord::Migration[8.1]
  def change
    create_table :mood_subscriptions do |t|
      t.references :user, null: false, foreign_key: { to_table: :spree_users }
      t.references :variant, null: false, foreign_key: { to_table: :spree_variants }
      t.references :original_order, null: false, foreign_key: { to_table: :spree_orders }
      t.references :ship_address, foreign_key: { to_table: :spree_addresses }
      t.references :bill_address, foreign_key: { to_table: :spree_addresses }
      t.integer :quantity, null: false, default: 1
      t.integer :interval_weeks, null: false
      t.string :status, null: false, default: "active"
      t.date :next_order_on, null: false
      t.integer :renewals_count, null: false, default: 0
      t.integer :failed_attempts, null: false, default: 0
      t.text :last_error
      t.datetime :last_renewed_at
      t.datetime :cancelled_at
      t.timestamps
    end
    add_index :mood_subscriptions, [ :status, :next_order_on ]

    # Cart lines bought as a subscription, and the price before the discount.
    add_column :spree_line_items, :subscription_interval_weeks, :integer
    add_column :spree_line_items, :subscription_discount_percent, :integer
    add_column :spree_line_items, :list_price, :decimal, precision: 10, scale: 2

    # Renewal orders point at their subscription; consent to auto-renewal.
    add_reference :spree_orders, :mood_subscription, foreign_key: { to_table: :mood_subscriptions }
    add_column :spree_orders, :auto_renew_consented_at, :datetime
  end
end
