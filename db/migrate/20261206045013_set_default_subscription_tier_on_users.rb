class SetDefaultSubscriptionTierOnUsers < ActiveRecord::Migration[8.1]
  def up
    change_column_default :users, :subscription_tier, from: nil, to: "free"
    execute "UPDATE users SET subscription_tier = 'free' WHERE subscription_tier IS NULL"
  end

  def down
    change_column_default :users, :subscription_tier, from: "free", to: nil
  end
end
