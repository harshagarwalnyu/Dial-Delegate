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
end
