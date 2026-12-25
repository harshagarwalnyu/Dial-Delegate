# Step definitions for features/3_CallHistoryReview.feature
#
# These steps are defined in Call Status Tracking (features/step_definitions/2_CallStatusTracking_steps.rb)
# and are reused here, not redefined:
#   Given I have a call request {string} with status {string}
#   Given another user has a call request {string} with status {string}
#   Given the call request {string} has these call attempts:
#   Then I should see a not found error
#   Then I should see {string} before {string}

def call_attempt(start_time, task)
  call_request = CallRequest.find_by!(task_description: task)
  Call.find_by!(call_request_id: call_request.id, start_time: Time.zone.parse(start_time))
end

Given('the call request {string} has the outcome summary {string}') do |task, summary|
  CallRequest.find_by!(task_description: task).update!(outcome_summary: summary)
end

Then('I should not see an outcome summary') do
  expect(page).not_to have_css(".outcome_summary")
end

Given('the attempt at {string} on {string} has this transcript:') do |start_time, task, table|
  lines = table.hashes.map { |row| "#{row["speaker"]}: #{row["text"]}" }
  call_attempt(start_time, task).update!(transcript: lines.join("\n"))
end

When('I go to the transcript page for the attempt at {string} on {string}') do |start_time, task|
  call = call_attempt(start_time, task)
  visit "/call_requests/#{call.call_request_id}/calls/#{call.id}"
end

Given('the call request {string} has a transcript containing {string}') do |task, keyword|
  call_request = CallRequest.find_by!(task_description: task)
  Call.create!(call_request_id: call_request.id, start_time: 1.hour.ago,
               end_time: 55.minutes.ago, outcome_status: "connected",
               transcript: "Business: Your confirmation number is #{keyword}.")
end
