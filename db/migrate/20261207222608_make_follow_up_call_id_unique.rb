class MakeFollowUpCallIdUnique < ActiveRecord::Migration[8.1]
  def change
    remove_index :follow_ups, :call_id
    add_index :follow_ups, :call_id, unique: true
  end
end
