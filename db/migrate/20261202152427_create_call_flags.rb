class CreateCallFlags < ActiveRecord::Migration[8.1]
  def change
    create_table :call_flags do |t|
      t.references :call, null: false, foreign_key: true
      t.references :flagged_by, null: false, foreign_key: { to_table: :users }
      t.string :category, null: false
      t.text :note

      t.timestamps
    end
  end
end
