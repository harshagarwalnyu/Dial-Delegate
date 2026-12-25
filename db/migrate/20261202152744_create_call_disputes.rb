class CreateCallDisputes < ActiveRecord::Migration[8.1]
  def change
    create_table :call_disputes do |t|
      t.references :call, null: false, foreign_key: true, index: { unique: true }
      t.references :user, null: false, foreign_key: true
      t.text :reason, null: false
      t.string :status, null: false, default: "open"
      t.text :resolution_note
      t.references :resolved_by, foreign_key: { to_table: :users }
      t.datetime :resolved_at
      t.integer :lock_version, null: false, default: 0

      t.timestamps
    end
  end
end
