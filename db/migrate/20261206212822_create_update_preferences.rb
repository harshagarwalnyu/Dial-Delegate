class CreateUpdatePreferences < ActiveRecord::Migration[8.1]
  def change
    create_table :update_preferences do |t|
      t.references :user, null: false, foreign_key: true, index: { unique: true }
      t.string :recap_frequency, null: false, default: "off"

      t.timestamps
    end
  end
end
