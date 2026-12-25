require "rails_helper"

RSpec.describe "PublishCallRecapJob", type: :job do
  it "does not publish a recap when recaps are off" do
    user = User.create!(
      first_name: "Recap",
      last_name: "Tester",
      email: "recap-job@example.com",
      password: "Password123!"
    )
    UpdatePreference.create!(user: user, recap_frequency: "off")

    expect {
      PublishCallRecapJob.perform_now(user.id, "2026-11-30")
    }.not_to change { UserUpdate.where(user_id: user.id).count }
  end
end
