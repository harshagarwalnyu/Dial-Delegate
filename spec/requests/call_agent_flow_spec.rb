require "rails_helper"

RSpec.describe "Call agent flow", type: :request do
  include ActiveJob::TestHelper

  let(:user) { User.create!(first_name: "Pat", last_name: "Lee", email: "pat@example.com", password: "password123") }
  let(:call_request) { user.call_requests.create!(task_description: "Cancel my gym membership") }
  let(:details) { { interpreted_task: "Cancel it", provider_name: "City Gym", subscription_details: "Member 42" } }

  before do
    BusinessContact.create!(business_name: "City Gym", category: "Fitness", phone_number: "+12125550100")
    post session_path, params: { email: user.email, password: "password123" }
  end

  it "calls the business once the user confirms, and shows the result" do
    perform_enqueued_jobs { patch confirm_call_request_path(call_request), params: { call_request: details } }
    get call_request_path(call_request)

    expect(response.body).to include("Completed", "City Gym confirmed: Cancel it")
  end

  it "does not start when details are missing" do
    expect { patch confirm_call_request_path(call_request), params: { call_request: details.merge(provider_name: "") } }
      .not_to have_enqueued_job(StartCallJob)
  end

  it "does not start twice" do
    call_request.update!(call_started: true, status: "in_progress")

    expect { patch confirm_call_request_path(call_request), params: { call_request: details } }
      .not_to have_enqueued_job(StartCallJob)
    expect(call_request.reload.provider_name).to be_nil
  end

  it "keeps a completed request completed when the user presses Cancel" do
    call_request.update!(status: "completed")
    patch cancel_call_request_path(call_request)

    expect(call_request.reload.status).to eq("completed")
  end

  it "does not drop the chosen business on a plain link visit" do
    get "/service_finder/cancel", params: { call_request_id: call_request.id }

    expect(response).to have_http_status(:not_found)
  end

  it "checks the monthly limit inside the user lock" do
    user.plan.monthly_call_requests.times { UsageRecorder.record_call_request(call_request) }
    statements = []
    subscriber = ActiveSupport::Notifications.subscribe("sql.active_record") { |event| statements << event.payload[:sql] }
    post call_requests_path, params: { call_request: { task_description: "One more" } }
    ActiveSupport::Notifications.unsubscribe(subscriber)

    limit_check = statements.index { |sql| sql.include?("SUM") && sql.include?("usage_records") }
    expect(response).to have_http_status(:unprocessable_content)
    expect(statements[0...limit_check].grep(/BEGIN|SAVEPOINT/i)).not_to be_empty
  end
end
