require "rails_helper"

RSpec.describe "Call request status", type: :request do
  let(:user) do
    User.create!(first_name: "Test", last_name: "User", email: "test@example.com", password: TEST_PASSWORD)
  end
  let(:details) do
    { interpreted_task: "Cancel the subscription", provider_name: "Example Provider",
      subscription_details: "Premium subscription" }
  end

  before { post session_path, params: { email: user.email, password: TEST_PASSWORD } }

  it "starts a new request as pending" do
    post call_requests_path, params: { call_request: { task_description: "Cancel my Netflix subscription" } }

    expect(user.call_requests.sole.status).to eq("pending")
  end

  it "refuses to confirm a request that was cancelled" do
    call_request = user.call_requests.create!(task_description: "Cancel my Netflix subscription", status: "cancelled")

    patch confirm_call_request_path(call_request), params: { call_request: details }

    expect(response).to redirect_to(call_requests_path)
    expect(flash[:alert]).to eq("This call request was cancelled and can't be confirmed")
    expect(call_request.reload.confirmed_at).to be_nil
  end

  it "refuses to change what the agent will say after the user confirmed it" do
    call_request = user.call_requests.create!(task_description: "Cancel my Netflix subscription",
                                              confirmed_at: Time.current, **details)

    patch call_request_path(call_request), params: { call_request: { interpreted_task: "Upgrade the plan" } }

    expect(flash[:alert]).to eq("This call request can no longer be changed")
    expect(call_request.reload.interpreted_task).to eq("Cancel the subscription")
  end

  it "keeps the result of a call that finishes while the user cancels" do
    call_request = user.call_requests.create!(task_description: "Cancel my Netflix subscription", status: "in_progress")
    allow_any_instance_of(CallRequest).to receive(:with_lock).and_wrap_original do |with_lock, *args, &block|
      CallRequest.where(id: call_request.id).update_all(status: "completed")
      with_lock.call(*args, &block)
    end

    patch cancel_call_request_path(call_request)

    expect(flash[:alert]).to eq("This call request is already finished")
    expect(call_request.reload.status).to eq("completed")
  end
end
