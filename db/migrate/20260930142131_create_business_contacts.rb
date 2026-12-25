class CreateBusinessContacts < ActiveRecord::Migration[8.1]
  def change
    create_table :business_contacts do |t|
      t.string :business_name
      t.string :phone_number
      t.string :category
      t.integer :avg_hold_time
      t.datetime :last_called_at

      t.timestamps
    end
  end
end
