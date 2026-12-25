require "rails_helper"

RSpec.describe CallRequest, type: :model do
  let(:user) do
    User.create!(first_name: "Test", last_name: "User", email: "test@example.com", password: TEST_PASSWORD)
  end

  it "rejects a business that does not exist" do
    call_request = CallRequest.new(user: user, task_description: "Cancel my Netflix", business_id: 99_999)

    expect(call_request).not_to be_valid
    expect(call_request.errors[:business]).to include("must exist")
  end

  it "accepts an existing business, or none at all" do
    business = BusinessContact.create!(business_name: "Netflix", phone_number: "18005550100", category: "Streaming")

    expect(CallRequest.new(user: user, task_description: "Cancel", business: business)).to be_valid
    expect(CallRequest.new(user: user, task_description: "Cancel")).to be_valid
  end

  it "keeps its calls as history, unlinked, when it is deleted" do
    call_request = user.call_requests.create!(task_description: "Cancel my Netflix")
    call = Call.create!(call_request: call_request, outcome_status: "completed")

    call_request.destroy!

    expect(call.reload.call_request_id).to be_nil
  end

  it "deletes its follow-ups when it is deleted" do
    call_request = user.call_requests.create!(task_description: "Cancel my Netflix")
    call = Call.create!(call_request: call_request, outcome_status: "no_answer")
    FollowUp.create!(call_request: call_request, call: call, scheduled_at: Time.current, status: "scheduled")

    expect { call_request.destroy! }.to change(FollowUp, :count).by(-1)
  end

  describe ".search" do
    it "matches % and _ as plain characters" do
      refund = user.call_requests.create!(task_description: "Get a 100% refund")
      plan_b = user.call_requests.create!(task_description: "Cancel plan_b")
      user.call_requests.create!(task_description: "Cancel planXb")

      expect(user.call_requests.search("100%")).to contain_exactly(refund)
      expect(user.call_requests.search("plan_b")).to contain_exactly(plan_b)
    end

    it "matches % in a call transcript" do
      call_request = user.call_requests.create!(task_description: "Call the bank")
      Call.create!(call_request: call_request, transcript: "Agent: You get 20% off")

      expect(user.call_requests.search("20%")).to contain_exactly(call_request)
    end
  end
end
