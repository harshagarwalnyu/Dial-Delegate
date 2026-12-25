class CreateAuditLogs < ActiveRecord::Migration[8.1]
  def change
    # Spec 2.8 names the column "changes" (jsonb). SQLite has no jsonb, and
    # "changes" clashes with ActiveRecord::Base#changes, so it is a json
    # column named audited_changes. Rows are never updated, so there is no
    # updated_at, and actor_id has no foreign key so entries outlive accounts.
    create_table :audit_logs do |t|
      t.integer :actor_id
      t.string :actor_role
      t.string :action, null: false
      t.string :auditable_type, null: false
      t.integer :auditable_id, null: false
      t.json :audited_changes, null: false, default: {}
      t.string :ip_address
      t.string :user_agent
      t.datetime :created_at, null: false
    end
    add_index :audit_logs, %i[auditable_type auditable_id]
    add_index :audit_logs, :actor_id
    add_index :audit_logs, :created_at
  end
end
