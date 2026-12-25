class AddCheckoutLockTokenToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :checkout_lock_token, :string
  end
end
