class IndexForeignKeyColumns < ActiveRecord::Migration[8.1]
  # These columns are looked up on every list page (a user's requests, a request's calls)
  # but had no index, so each lookup scanned the whole table.
  def change
    add_index :call_requests, :user_id
    add_index :call_requests, :business_id
    add_index :calls, :call_request_id
    add_index :calls, :business_contact_id
    # The unique [user_id, provider] index already serves lookups by user_id alone.
    remove_index :integrations, :user_id, name: "index_integrations_on_user_id"
  end
end
