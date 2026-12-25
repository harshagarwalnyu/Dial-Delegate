require "rails_helper"

RSpec.describe "PublishCallUpdateJob", type: :job do
    include ActiveJob::TestHelper
    it "publishes one alert for a completed call even when processed twice" do
    user = User.create!(
      first_name: "Updates",
      last_name: "Tester",
      email: "updates-job@example.com",
      password: "Password123!"
    )
    UpdatePreference.create!(user: user, completed_calls: true)
    request = CallRequest.create!(user_id: user.id, task_description: "Book a table")
    call = Call.create!(
      call_request_id: request.id,
      outcome_status: "completed",
      start_time: 5.minutes.ago,
      end_time: Time.current
    )

    2.times { PublishCallUpdateJob.perform_now(call.id) }

    expect(UserUpdate.where(user_id: user.id).pluck(:title))
      .to eq([ "Book a table — Completed" ])
  end
    it "enqueues an alert when an existing call finishes" do
    user = User.create!(
      first_name: "Updates",
      last_name: "Tester",
      email: "updates-finish@example.com",
      password: "Password123!"
    )
    UpdatePreference.create!(user: user, completed_calls: true)
    request = CallRequest.create!(user_id: user.id, task_description: "Book a table")
    call = Call.create!(call_request_id: request.id, start_time: 5.minutes.ago)

    expect {
      call.update!(outcome_status: "completed", end_time: Time.current)
    }.to have_enqueued_job(PublishCallUpdateJob).with(call.id)
  end
  [
    [ "connected", :completed_calls, "Completed" ],
    [ "no_answer", :failed_calls, "Failed" ],
    [ "voicemail", :failed_calls, "Failed" ]
  ].each do |outcome_status, preference, label|
    it "publishes the correct alert when a call finishes with #{outcome_status}" do
      user = User.create!(
        first_name: "Updates",
        last_name: "Tester",
        email: "attempt-alert@example.com",
        password: "Password123!"
      )
      UpdatePreference.create!(user: user, preference => true)
      request = CallRequest.create!(user_id: user.id, task_description: "Book a table")
      call = Call.create!(call_request_id: request.id, start_time: 5.minutes.ago)

      expect {
        call.update!(outcome_status: outcome_status, end_time: Time.current)
      }.to have_enqueued_job(PublishCallUpdateJob).with(call.id)

      PublishCallUpdateJob.perform_now(call.id)

      expect(UserUpdate.where(user_id: user.id).pluck(:title))
        .to eq([ "Book a table — #{label}" ])
    end
  end
  it "updates the existing alert when a failed call is corrected to connected" do
    user = User.create!(
      first_name: "Updates",
      last_name: "Tester",
      email: "corrected-alert@example.com",
      password: "Password123!"
    )
    UpdatePreference.create!(user: user, completed_calls: true, failed_calls: true)
    request = CallRequest.create!(user_id: user.id, task_description: "Book a table")
    call = Call.create!(
      call_request_id: request.id,
      outcome_status: "no_answer",
      start_time: 5.minutes.ago,
      end_time: Time.current
    )

    PublishCallUpdateJob.perform_now(call.id)

    alerts = UserUpdate.where(user_id: user.id)
    expect(alerts.pluck(:title)).to eq([ "Book a table — Failed" ])
    alert = alerts.sole

    expect {
      call.update!(outcome_status: "connected")
    }.to have_enqueued_job(PublishCallUpdateJob).with(call.id)

    PublishCallUpdateJob.perform_now(call.id)

    expect(alerts.count).to eq(1)
    expect(alert.reload.title).to eq("Book a table — Completed")
  end
  it "skips finished calls with no call request" do
    call = Call.create!(start_time: 5.minutes.ago)

    expect {
      call.update!(outcome_status: "failed", end_time: Time.current)
    }.not_to have_enqueued_job(PublishCallUpdateJob)

    expect {
      PublishCallUpdateJob.perform_now(call.id)
    }.not_to change(UserUpdate, :count)
  end
end
