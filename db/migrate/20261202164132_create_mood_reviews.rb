class CreateMoodReviews < ActiveRecord::Migration[8.1]
  def change
    create_table :mood_reviews do |t|
      t.references :product, null: false, foreign_key: { to_table: :spree_products }
      t.references :user, null: false, foreign_key: { to_table: :spree_users }
      t.integer :rating, null: false
      t.string :title, null: false
      t.text :body, null: false
      t.boolean :verified_buyer, null: false, default: false
      t.datetime :approved_at
      t.timestamps
    end
    add_index :mood_reviews, [ :product_id, :approved_at ]
    add_index :mood_reviews, [ :user_id, :product_id ], unique: true
  end
end
