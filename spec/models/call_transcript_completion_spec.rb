require "rails_helper"

RSpec.describe Call, type: :model do
  it "saves the final transcript in conversation order when the call ends" do
    user = User.create!(
      first_name: "Transcript",
      last_name: "Owner",
      email: "transcript-completion@example.com",
      password: "Password123!"
    )
    call_request = CallRequest.create!(
      user_id: user.id,
      task_description: "Reschedule an appointment"
    )
    call = described_class.create!(
      call_request_id: call_request.id,
      start_time: 5.minutes.ago,
      outcome_status: "in_progress"
    )

    LiveTranscript.publish!(call: call, sequence: 2, speaker: "Business", text: "Friday works.")
    LiveTranscript.publish!(call: call, sequence: 1, speaker: "Agent", text: "What day works?")

    call.update!(end_time: Time.current, outcome_status: "completed")

    expected_text = "Agent: What day works?\nBusiness: Friday works."
    expect(Transcript.find_by!(call_id: call.id).full_text).to eq(expected_text)
    expect(call.reload.transcript).to eq(expected_text)
  end
end
