class CreateSubscriptions < ActiveRecord::Migration[8.1]
  def change
    create_table :subscriptions do |t|
      t.references :user, null: false, foreign_key: true, index: { unique: true }
      t.string :plan_tier, null: false, default: "pro"
      t.string :stripe_customer_id
      t.string :stripe_subscription_id
      t.string :status, null: false, default: "active"
      t.date :renewal_date
      t.decimal :price, precision: 8, scale: 2
      t.boolean :cancel_at_period_end, null: false, default: false
      t.string :discount_code

      t.timestamps
    end
    add_index :subscriptions, :stripe_subscription_id, unique: true
  end
end
