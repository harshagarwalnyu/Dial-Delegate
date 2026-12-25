require "rails_helper"

RSpec.describe CallAgent do
  include ActiveJob::TestHelper

  let(:tier) { "pro" }
  let(:user) do
    User.create!(first_name: "Pat", last_name: "Lee", email: "pat@example.com",
                 password: "password123", subscription_tier: tier)
  end
  let(:phone) { "+12125550100" }
  let(:business) { BusinessContact.create!(business_name: "City Gym", category: "Fitness", phone_number: phone) }
  let(:call_request) do
    user.call_requests.create!(task_description: "Cancel my gym membership", interpreted_task: "Cancel the membership",
                               provider_name: "City Gym", subscription_details: "Member 42",
                               business: business, confirmed_at: Time.current)
  end
  let(:call) { call_request.calls.last }

  it "completes the request, saves the transcript and bills the minutes" do
    described_class.start(call_request)

    expect(call_request.reload).to have_attributes(status: "completed", call_started: true,
                                                   outcome_summary: "City Gym confirmed: Cancel the membership")
    expect(call).to have_attributes(outcome_status: "connected", callee: "City Gym", phone_number_dialed: phone)
    expect(call.transcript).to include("Agent: The request is: Cancel the membership", "Agent: Member 42")
    expect(user.usage_records.metric("call_minutes").sum(:quantity)).to eq(1)
    expect(business.reload.last_called_at).to be_present
  end

  it "places one call when started twice" do
    2.times { described_class.start(CallRequest.find(call_request.id)) }

    expect(call_request.calls.count).to eq(1)
  end

  it "does not call before the user confirms" do
    call_request.update!(confirmed_at: nil)
    described_class.start(call_request)

    expect(call_request.calls).to be_empty
    expect(call_request.reload.status).to eq("pending")
  end

  it "stops talking and keeps the request cancelled when the user cancels mid-call" do
    provider = Class.new do
      def converse(call)
        yield "Agent", "Hello"
        CallRequest.find(call.call_request_id).update!(status: "cancelled")
        yield "Agent", "Still there?"
        "connected"
      end
    end.new
    call = call_request.calls.create!(start_time: Time.current)
    described_class.new(call, provider: provider).run

    expect(call_request.reload.status).to eq("cancelled")
    expect(call.reload).to have_attributes(outcome_status: "cancelled", transcript: "Agent: Hello")
  end

  it "ends the call and fails the request when the provider breaks" do
    provider = Class.new { def converse(_call) = raise("line dropped") }.new
    call = call_request.calls.create!(start_time: Time.current)
    described_class.new(call, provider: provider).run

    expect(call.reload).to have_attributes(outcome_status: "failed", end_time: be_present)
    expect(call_request.reload.status).to eq("failed")
  end

  it "fails with a reason when no business matches" do
    call_request.update!(business: nil, provider_name: "Nobody Inc")
    described_class.start(call_request)

    expect(call_request.reload).to have_attributes(status: "failed",
                                                   outcome_summary: "No phone number is known for Nobody Inc")
  end

  context "when nobody answers" do
    let(:phone) { "+12125550101" }

    it "schedules a follow-up for a Pro user, without billing" do
      expect { described_class.start(call_request) }.to have_enqueued_job(PlaceDueFollowUpsJob)

      expect(call_request.reload.status).to eq("in_progress")
      expect(call_request.follow_ups.sole.status).to eq("scheduled")
      expect(user.usage_records.metric("call_minutes")).to be_empty
    end

    it "gives up after the last attempt" do
      described_class.start(call_request)
      perform_enqueued_jobs do
        2.times { |n| FollowUp.place_due((n + 1).days.from_now) }
      end

      expect(call_request.calls.count).to eq(CallRequest::MAX_ATTEMPTS)
      expect(call_request.reload.status).to eq("failed")
    end

    context "with a Free user" do
      let(:tier) { "free" }

      it "fails the request instead of leaving it in progress" do
        described_class.start(call_request)

        expect(call_request.reload.status).to eq("failed")
        expect(call_request.follow_ups).to be_empty
      end
    end
  end
end
