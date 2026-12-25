class AddStripeEventCreatedAtToSubscriptions < ActiveRecord::Migration[8.1]
  def change
    add_column :subscriptions, :stripe_event_created_at, :datetime
  end
end
