class AddDateOfBirthToSpreeOrders < ActiveRecord::Migration[8.1]
  def change
    add_column :spree_orders, :date_of_birth, :date
  end
end
