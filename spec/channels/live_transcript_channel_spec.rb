require "rails_helper"

RSpec.describe LiveTranscriptChannel, type: :channel do
  def create_user(email, tier: "pro")
    User.create!(
      first_name: "Live",
      last_name: "Viewer",
      email: email,
      password: "Password123!",
      subscription_tier: tier
    )
  end

  let(:owner) { create_user("transcript-owner@example.com") }
  let(:call) do
    request = CallRequest.create!(
      user_id: owner.id,
      task_description: "Reschedule an appointment"
    )
    Call.create!(
      call_request_id: request.id,
      start_time: Time.current,
      outcome_status: "in_progress"
    )
  end

  it "rejects a signed-out subscriber" do
    stub_connection current_user: nil
    subscribe call_id: call.id

    expect(subscription).to be_rejected
  end

  it "rejects a Free user who owns the call" do
    owner.update!(subscription_tier: "free")
    stub_connection current_user: owner
    subscribe call_id: call.id

    expect(subscription).to be_rejected
  end

  it "rejects a Pro user who does not own the call" do
    stub_connection current_user: create_user("other-viewer@example.com")
    subscribe call_id: call.id

    expect(subscription).to be_rejected
  end

  it "rejects a Pro owner after the call has ended" do
    call.update!(end_time: Time.current)
    stub_connection current_user: owner
    subscribe call_id: call.id

    expect(subscription).to be_rejected
  end

  it "streams the active call for its Pro owner" do
    stub_connection current_user: owner
    subscribe call_id: call.id

    expect(subscription).to be_confirmed
    expect(subscription).to have_stream_for(call)
  end

  it "sends saved segments on each sync, including a late segment" do
    LiveTranscript.publish!(call: call, sequence: 2, speaker: "Business", text: "Friday works.")
    stub_connection current_user: owner
    subscribe call_id: call.id

    perform :sync
    expect(transmissions.map { |segment| segment.fetch("sequence") }).to eq([ 2 ])

    LiveTranscript.publish!(call: call, sequence: 1, speaker: "Agent", text: "What day works?")

    perform :sync
    expect(transmissions.last(2).map { |segment| segment.fetch("sequence") }).to eq([ 1, 2 ])
  end
end
