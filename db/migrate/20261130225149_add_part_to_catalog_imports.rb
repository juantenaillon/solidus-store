class AddPartToCatalogImports < ActiveRecord::Migration[8.1]
  def change
    add_column :catalog_imports, :part, :integer
  end
end
