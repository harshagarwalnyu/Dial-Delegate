require "rails_helper"

RSpec.describe "EnqueueWeeklyCallRecapsJob", type: :job do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  it "queues the previous week's recap only for users with Weekly enabled" do
    weekly_user = User.create!(
      first_name: "Weekly",
      last_name: "Tester",
      email: "weekly-recap@example.com",
      password: "Password123!"
    )
    off_user = User.create!(
      first_name: "Opted Out",
      last_name: "Tester",
      email: "recap-off@example.com",
      password: "Password123!"
    )
    UpdatePreference.create!(user: weekly_user, recap_frequency: "weekly")
    UpdatePreference.create!(user: off_user, recap_frequency: "off")

    travel_to Time.zone.local(2026, 12, 7, 9) do
      expect {
        EnqueueWeeklyCallRecapsJob.perform_now
      }.to have_enqueued_job(PublishCallRecapJob).with(weekly_user.id, "2026-11-30")
        .and have_enqueued_job(PublishCallRecapJob).exactly(:once)
    end
  end
end
