require "rails_helper"

RSpec.describe "Live transcripts", type: :request do
  let(:password) { "Password123!" }
  let(:user) do
    User.create!(
      first_name: "Live",
      last_name: "Viewer",
      email: "live-viewer@example.com",
      password: password,
      subscription_tier: "pro"
    )
  end

  def create_call_for(owner)
    call_request = CallRequest.create!(
      user_id: owner.id,
      task_description: "Reschedule an appointment"
    )
    Call.create!(
      call_request_id: call_request.id,
      start_time: Time.current,
      outcome_status: "in_progress"
    )
  end

  before do
    post "/session", params: { email: user.email, password: password }
  end

  it "shows the live transcript feed to a Pro user who owns the call" do
    call = create_call_for(user)

    get "/calls/#{call.id}/live_transcript"

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("data-live-transcript")
  end

  it "shows an upgrade prompt to a Free user who owns the call" do
    user.update!(subscription_tier: "free")
    call = create_call_for(user)

    get "/calls/#{call.id}/live_transcript"

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Upgrade to Pro")
    expect(response.body).not_to include("data-live-transcript")
  end

  it "returns 404 without exposing another user's transcript" do
    owner = User.create!(
      first_name: "Call",
      last_name: "Owner",
      email: "live-owner@example.com",
      password: password,
      subscription_tier: "pro"
    )
    call = create_call_for(owner)
    LiveTranscript.publish!(call: call, sequence: 1, speaker: "Business", text: "Private confirmation.")

    get "/calls/#{call.id}/live_transcript"

    expect(response).to have_http_status(:not_found)
    expect(response.body).not_to include("Private confirmation.")
  end
end
