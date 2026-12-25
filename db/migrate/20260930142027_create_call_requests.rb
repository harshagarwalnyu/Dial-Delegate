class CreateCallRequests < ActiveRecord::Migration[8.1]
  def change
    create_table :call_requests do |t|
      t.integer :user_id
      t.text :task_description
      t.integer :business_id
      t.string :status
      t.string :priority
      t.datetime :scheduled_time

      t.timestamps
    end
  end
end
