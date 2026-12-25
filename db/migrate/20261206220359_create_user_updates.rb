class CreateUserUpdates < ActiveRecord::Migration[8.1]
  def change
    create_table :user_updates do |t|
      t.references :user, null: false, foreign_key: true
      t.string :title, null: false
      t.string :deduplication_key, null: false
      t.timestamps
    end
    add_index :user_updates, [ :user_id, :deduplication_key ], unique: true
  end
end
