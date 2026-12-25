Before("@live_transcript_browser and @javascript") do
  Capybara.current_driver = :selenium_chrome_headless
end

def create_live_transcription_call(owner:, outcome:)
  request = CallRequest.create!(
    user_id: owner.id,
    task_description: "Reschedule an appointment"
  )

  Call.create!(
    call_request_id: request.id,
    start_time: 5.minutes.ago,
    end_time: outcome == "completed" ? Time.current : nil,
    outcome_status: outcome
  )
end

Given("my live transcription account is on the {string} plan") do |tier|
  @current_user.update!(subscription_tier: tier)
end

Given("I have an in-progress call for live transcription") do
  @live_transcription_call = create_live_transcription_call(
    owner: @current_user,
    outcome: "in_progress"
  )
end

Given("I have a completed call with saved transcript text {string}") do |text|
  @live_transcription_call = create_live_transcription_call(
    owner: @current_user,
    outcome: "completed"
  )
  Transcript.create!(
    call_id: @live_transcription_call.id,
    full_text: text
  )
end
Given("another user owns an in-progress call for live transcription with private text {string}") do |text|
  owner = User.new(
    first_name: "Transcript",
    last_name: "Owner",
    email: "live-transcript-owner@example.com",
    role: "user",
    subscription_tier: "pro"
  )
  owner.password = TEST_PASSWORD if owner.respond_to?(:password=)
  owner.save!

  @live_transcription_call = create_live_transcription_call(
    owner: owner,
    outcome: "in_progress"
  )
  Transcript.create!(
    call_id: @live_transcription_call.id,
    timestamped_segments: [
      {
        sequence: 1,
        timestamp: @live_transcription_call.start_time.iso8601,
        speaker_label: "Business",
        text: text
      }
    ]
  )
end

When("I open the live transcript") do
  expect(page).to have_current_path("/") if Capybara.current_driver == :selenium_chrome_headless

  visit "/calls/#{@live_transcription_call.id}/live_transcript"
  expect(page).to have_current_path("/calls/#{@live_transcription_call.id}/live_transcript")
end

When("the transcription service publishes segment {int} from {string} saying {string}") do |sequence, speaker, speech|
  expect(page).to have_css('[data-live-transcript][data-connected="true"]')

  LiveTranscript.publish!(
    call: @live_transcription_call,
    sequence: sequence,
    speaker: speaker,
    text: speech
  )
end

Then("I should see the live transcript line {string} once") do |line|
  within("[data-live-transcript]") do
    expect(page).to have_css("[data-transcript-segment]", exact_text: line, count: 1)
  end
end

Then("the live transcript should show {string} before {string}") do |first, second|
  within("[data-live-transcript]") do
    expect(page).to have_css("[data-transcript-segment]", exact_text: first)
    expect(page).to have_css("[data-transcript-segment]", exact_text: second)

    lines = all("[data-transcript-segment]").map(&:text)
    expect(lines.index(first)).to be < lines.index(second)
  end
end

Then("I should see a live transcription upgrade link") do
  expect(page).to have_link("Upgrade to Pro")
end

Then("the live transcript feed should be available") do
  expect(page).to have_css("[data-live-transcript]")
end

Then("the live transcript feed should be unavailable") do
  expect(page).not_to have_css("[data-live-transcript]")
end

Then("the live transcript request should return {int}") do |status|
  expect(page.status_code).to eq(status)
end
