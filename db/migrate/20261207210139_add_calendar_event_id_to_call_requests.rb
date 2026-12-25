class AddCalendarEventIdToCallRequests < ActiveRecord::Migration[8.1]
  def change
    add_column :call_requests, :calendar_event_id, :string
  end
end
