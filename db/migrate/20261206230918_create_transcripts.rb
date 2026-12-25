class CreateTranscripts < ActiveRecord::Migration[8.1]
  def change
    create_table :transcripts do |t|
      t.references :call, null: false, foreign_key: true, index: { unique: true }
      t.text :full_text
      t.json :timestamped_segments, default: [], null: false
      t.timestamps
    end
  end
end
