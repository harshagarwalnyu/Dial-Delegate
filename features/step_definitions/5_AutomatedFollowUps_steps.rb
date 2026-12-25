def follow_up_call_request(task)
  CallRequest.find_by!(user_id: @current_user.id, task_description: task)
end

def follow_up_date
  @follow_up_date || 1.day.from_now
end

Given('I am signed in as a Pro user') do
  @current_user = create_user_with_role("user")
  @current_user.update!(subscription_tier: "pro")
end

# Reused from Call Status Tracking (features/step_definitions/2_CallStatusTracking_steps.rb):
#   Given I have a call request {string} with status {string}

Given('the verified follow-up date is {string}') do |date|
  @follow_up_date = Time.zone.parse(date)
end

When('a call attempt for the call request {string} ends with outcome {string}') do |task, outcome|
  call = follow_up_call_request(task).calls.create!(outcome_status: outcome, start_time: Time.current, end_time: Time.current)
  FollowUp.schedule(call, follow_up_date)
end

Then('the call request {string} should have a follow-up scheduled at {string}') do |task, date|
  follow_up = follow_up_call_request(task).follow_ups.last
  expect(follow_up.status).to eq("scheduled")
  expect(follow_up.scheduled_at).to eq(Time.zone.parse(date))
end

Then('the call request {string} should have status {string}') do |task, status|
  expect(follow_up_call_request(task).status).to eq(status)
end

When('a call attempt for the call request {string} ends with outcome {string} and completes the request') do |task, outcome|
  call_request = follow_up_call_request(task)
  call = call_request.calls.create!(outcome_status: outcome, start_time: Time.current, end_time: Time.current)
  call_request.update!(status: "completed")
  FollowUp.schedule(call, follow_up_date)
end

Then('the call request {string} should have no follow-ups') do |task|
  expect(follow_up_call_request(task).follow_ups.count).to eq(0)
end

Given('my plan is {string}') do |plan|
  @current_user.update!(subscription_tier: plan)
end

Given('the call request {string} has a follow-up call in progress from a {string} attempt') do |task, outcome|
  @call_request = follow_up_call_request(task)
  failed_call = @call_request.calls.create!(outcome_status: outcome, start_time: 1.hour.ago, end_time: 1.hour.ago)
  FollowUp.create!(call_request: @call_request, call: failed_call, scheduled_at: Time.current, status: "placed")
  @call_request.calls.create!(start_time: Time.current)
end

When('the system tries to schedule another follow-up from that {string} attempt') do |outcome|
  failed_call = @call_request.calls.find_by!(outcome_status: outcome)
  FollowUp.schedule(failed_call, follow_up_date)
end

Then('the call request {string} should have {int} follow-up(s)') do |task, count|
  expect(follow_up_call_request(task).follow_ups.count).to eq(count)
end

Then('the follow-up call for the call request {string} should still be in progress') do |task|
  expect(follow_up_call_request(task).calls.where(outcome_status: nil).count).to eq(1)
end

Given('the call request {string} has a follow-up scheduled at {string}') do |task, date|
  call_request = follow_up_call_request(task)
  failed_call = call_request.calls.create!(outcome_status: "no_answer", start_time: 1.hour.ago, end_time: 1.hour.ago)
  FollowUp.create!(call_request: call_request, call: failed_call, scheduled_at: Time.zone.parse(date), status: "scheduled")
end

When('the scheduler runs at {string}') do |time|
  FollowUp.place_due(Time.zone.parse(time))
end

Then('{int} call attempt(s) should be placed for the call request {string}') do |count, task|
  expect(follow_up_call_request(task).calls.where(outcome_status: nil).count).to eq(count)
end

Then('the follow-up for the call request {string} should have status {string}') do |task, status|
  expect(follow_up_call_request(task).follow_ups.last.status).to eq(status)
end

Given('the call request {string} has attempts remaining') do |task|
  expect(follow_up_call_request(task).calls.count).to be < CallRequest::MAX_ATTEMPTS
end

When('the follow-up call for the call request {string} ends with outcome {string}') do |task, outcome|
  call = follow_up_call_request(task).calls.find_by!(outcome_status: nil)
  call.update!(outcome_status: outcome, end_time: Time.current)
  FollowUp.schedule(call, follow_up_date)
end

When('the follow-up call for the call request {string} ends with outcome {string} and completes the request') do |task, outcome|
  call_request = follow_up_call_request(task)
  call = call_request.calls.find_by!(outcome_status: nil)
  call.update!(outcome_status: outcome, end_time: Time.current)
  call_request.update!(status: "completed")
  FollowUp.schedule(call, follow_up_date)
end

Given('the call request {string} has been cancelled') do |task|
  follow_up_call_request(task).update!(status: "cancelled")
end

Given('the call request {string} has {int} attempt remaining') do |task, count|
  call_request = follow_up_call_request(task)
  (CallRequest::MAX_ATTEMPTS - count).times do
    call_request.calls.create!(outcome_status: "no_answer", start_time: 1.hour.ago, end_time: 1.hour.ago)
  end
end
