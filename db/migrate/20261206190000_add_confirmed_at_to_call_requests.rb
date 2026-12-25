class AddConfirmedAtToCallRequests < ActiveRecord::Migration[8.1]
  def change
    add_column :call_requests, :confirmed_at, :datetime
  end
end
