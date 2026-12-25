class AddCheckoutLockedUntilToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :checkout_locked_until, :datetime
  end
end
