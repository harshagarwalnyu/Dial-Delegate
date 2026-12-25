class CreateCalls < ActiveRecord::Migration[8.1]
  def change
    create_table :calls do |t|
      t.integer :call_request_id
      t.integer :business_contact_id
      t.string :callee
      t.datetime :start_time
      t.datetime :end_time
      t.integer :duration
      t.string :outcome_status
      t.text :transcript
      t.string :phone_number_dialed
      t.string :recording_url

      t.timestamps
    end
  end
end
