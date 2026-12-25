require "rails_helper"

RSpec.describe "LiveTranscript" do
  it "stores segments in sequence order and ignores repeated delivery" do
    user = User.create!(
      first_name: "Live",
      last_name: "Tester",
      email: "live-transcript@example.com",
      password: "Password123!",
      subscription_tier: "pro"
    )
    request = CallRequest.create!(
      user_id: user.id,
      task_description: "Reschedule an appointment"
    )
    call = Call.create!(
      call_request_id: request.id,
      start_time: Time.current,
      outcome_status: "in_progress"
    )

    LiveTranscript.publish!(call: call, sequence: 2, speaker: "Business", text: "Friday works.")
    LiveTranscript.publish!(call: call, sequence: 1, speaker: "Agent", text: "What day works?")
    LiveTranscript.publish!(call: call, sequence: 2, speaker: "Business", text: "Friday works.")

    segments = Transcript.find_by!(call_id: call.id).timestamped_segments

    expect(segments.map { |segment| segment.fetch("sequence") }).to eq([ 1, 2 ])
    expect(segments.map { |segment| segment.fetch("speaker_label") }).to eq([ "Agent", "Business" ])
    expect(segments.map { |segment| segment.fetch("text") }).to eq([ "What day works?", "Friday works." ])
  end
end
