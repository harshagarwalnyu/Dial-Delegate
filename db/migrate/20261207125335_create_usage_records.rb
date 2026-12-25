class CreateUsageRecords < ActiveRecord::Migration[8.1]
  def change
    create_table :usage_records do |t|
      t.references :user, null: false, foreign_key: true, index: false
      t.references :call, foreign_key: false
      t.string :metric, null: false
      t.integer :quantity, null: false, default: 0
      t.date :billing_period_start, null: false

      t.timestamps
    end
    add_index :usage_records, %i[user_id billing_period_start metric]
  end
end
