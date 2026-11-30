class CreateCatalogImports < ActiveRecord::Migration[8.1]
  def change
    create_table :catalog_imports do |t|
      t.string :status, null: false, default: "pending"
      t.boolean :remove_missing, null: false, default: false
      t.json :stats, null: false, default: {}
      t.text :log
      t.references :user
      t.datetime :started_at
      t.datetime :finished_at
      t.timestamps
    end
  end
end
