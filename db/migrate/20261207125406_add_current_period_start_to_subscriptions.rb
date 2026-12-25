class AddCurrentPeriodStartToSubscriptions < ActiveRecord::Migration[8.1]
  def change
    add_column :subscriptions, :current_period_start, :date
  end
end
