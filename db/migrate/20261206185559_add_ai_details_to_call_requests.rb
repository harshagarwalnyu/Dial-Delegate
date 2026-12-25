class AddAiDetailsToCallRequests < ActiveRecord::Migration[8.1]
  def change
    add_column :call_requests, :interpreted_task, :text
    add_column :call_requests, :provider_name, :string
    add_column :call_requests, :subscription_details, :text
    add_column :call_requests, :call_started, :boolean, default: false, null: false
  end
end
