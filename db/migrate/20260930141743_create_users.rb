class CreateUsers < ActiveRecord::Migration[8.1]
  def change
    create_table :users do |t|
      t.string :first_name
      t.string :last_name
      t.string :email
      t.string :role
      t.string :phone
      t.string :preferred_language
      t.string :subscription_tier

      t.timestamps
    end
  end
end
