class AddStatusAndRoleDefaultToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :status, :string, null: false, default: "active"
    change_column_default :users, :role, from: nil, to: "user"
  end
end
