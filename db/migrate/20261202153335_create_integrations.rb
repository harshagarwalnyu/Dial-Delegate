class CreateIntegrations < ActiveRecord::Migration[8.1]
  def change
    create_table :integrations do |t|
      t.references :user, null: false, foreign_key: true
      t.string :provider, null: false
      t.string :account_email
      t.string :scopes
      t.text :access_token
      t.text :refresh_token
      t.datetime :expires_at
      t.string :status, null: false, default: "connected"

      t.timestamps
    end
    add_index :integrations, [ :user_id, :provider ], unique: true
  end
end
