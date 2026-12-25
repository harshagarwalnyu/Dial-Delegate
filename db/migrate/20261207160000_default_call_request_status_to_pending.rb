class DefaultCallRequestStatusToPending < ActiveRecord::Migration[8.1]
  def up
    change_column_default :call_requests, :status, "pending"
    execute "UPDATE call_requests SET status = 'pending' WHERE status IS NULL"
  end

  def down
    change_column_default :call_requests, :status, nil
  end
end
