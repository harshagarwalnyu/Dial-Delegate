class AddCallAlertsToUpdatePreferences < ActiveRecord::Migration[8.1]
  def change
    add_column :update_preferences, :completed_calls, :boolean, default: false, null: false
    add_column :update_preferences, :failed_calls, :boolean, default: false, null: false
  end
end
