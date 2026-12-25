class AddBodyToUserUpdates < ActiveRecord::Migration[8.1]
  def change
    add_column :user_updates, :body, :text
  end
end
