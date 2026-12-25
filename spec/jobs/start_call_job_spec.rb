require "rails_helper"

RSpec.describe StartCallJob do
  include ActiveJob::TestHelper

  let(:user) { User.create!(first_name: "Pat", last_name: "Lee", email: "pat@example.com", password: "password123") }
  let(:call_request) { user.call_requests.create!(task_description: "Call the gym", confirmed_at: Time.current) }

  it "waits for the booked time" do
    call_request.update!(scheduled_time: 2.hours.from_now)

    expect { described_class.perform_now(call_request) }
      .to have_enqueued_job(described_class).at(call_request.scheduled_time)
    expect(call_request.calls).to be_empty
  end

  it "calls right away when no time is booked" do
    described_class.perform_now(call_request)

    expect(call_request.calls.count).to eq(1)
  end
end
