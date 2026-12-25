require "rails_helper"
require Rails.root.join("db/migrate/20261207150000_backfill_user_roles")

RSpec.describe BackfillUserRoles do
  it "gives every account created before roles had a default the user role" do
    old_account = User.create!(first_name: "Old", last_name: "Account", email: "old@example.com", password: TEST_PASSWORD)
    old_account.update_column(:role, nil)
    staff = User.create!(first_name: "Erin", last_name: "Staff", email: "erin@example.com", role: "employee",
                         password: TEST_PASSWORD)

    ActiveRecord::Migration.suppress_messages { described_class.new.migrate(:up) }

    expect(old_account.reload.role).to eq("user")
    expect(staff.reload.role).to eq("employee")
  end
end
