Given('I have a call request {string} with status {string}') do |task, status|
  CallRequest.create!(user_id: @current_user.id, task_description: task, status: status)
end

Given('I have no call requests') do
  CallRequest.where(user_id: @current_user.id).destroy_all
end

When('I visit a call request that does not exist') do
  visit "/call_requests/999999"
end

Then('I should see a not found error') do
  expect(page.status_code).to eq(404)
end

Given('another user has a call request {string} with status {string}') do |task, status|
  @other_user = User.create!(first_name: "Other", last_name: "User", email: "other@example.com", role: "user", password: TEST_PASSWORD)
  CallRequest.create!(user_id: @other_user.id, task_description: task, status: status)
end

Given('I have a call request {string} that was cancelled while in progress') do |task|
  call_request = CallRequest.create!(user_id: @current_user.id, task_description: task, status: "in_progress")
  call_request.update!(status: "cancelled")
end

When('I visit {page} for that other user') do |page_name|
  visit "#{path_to(page_name)}?user_id=#{@other_user.id}"
end

Given('I have {int} call requests') do |count|
  count.times do |i|
    CallRequest.create!(user_id: @current_user.id, task_description: "Call request #{i + 1}", status: "pending")
  end
end

Then('I should see {int} call requests') do |count|
  expect(page).to have_css(".call_request", count: count)
end

Given('the call request {string} has these call attempts:') do |task, table|
  call_request = CallRequest.find_by!(task_description: task)
  table.hashes.each do |row|
    Call.create!(call_request_id: call_request.id, start_time: row["start_time"],
                 end_time: row["end_time"], outcome_status: row["outcome_status"])
  end
end

Then('I should see {string} before {string}') do |first, second|
  expect(page.body.index(first)).to be < page.body.index(second)
end
