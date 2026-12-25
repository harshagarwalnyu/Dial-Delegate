def save_call_update_preferences(**attributes)
  preference = UpdatePreference.find_or_initialize_by(user_id: @current_user.id)
  preference.update!(attributes)
end

Given("my completed-call alerts are enabled") do
  save_call_update_preferences(completed_calls: true)
end

Given("my completed-call alerts are disabled") do
  save_call_update_preferences(completed_calls: false)
end

Given("my failed-call alerts are enabled") do
  save_call_update_preferences(failed_calls: true)
end

Given("my failed-call alerts are disabled") do
  save_call_update_preferences(failed_calls: false)
end

Given("my call recap frequency is {string}") do |frequency|
  save_call_update_preferences(recap_frequency: frequency)
end

def create_finished_update_call(user:, title:, outcome:, finished_at:)
  request = CallRequest.create!(
    user_id: user.id,
    task_description: title
  )

  Call.create!(
    call_request_id: request.id,
    outcome_status: outcome,
    start_time: finished_at - 2.minutes,
    end_time: finished_at
  )
end

Given("I have a finished call called {string} with outcome {string}") do |title, outcome|
  @updates_period_start = Time.current.beginning_of_week - 1.week
  @updates_finished_call = create_finished_update_call(
    user: @current_user,
    title: title,
    outcome: outcome,
    finished_at: @updates_period_start + 1.day
  )
end

When("I open my update preferences") do
  visit "/update_preferences"
end

When("I open my call updates inbox") do
  visit "/updates"
end

When("the finished call is processed for user updates") do
  PublishCallUpdateJob.perform_now(@updates_finished_call.id)
end

When("the previous week's call recap is processed") do
  PublishCallRecapJob.perform_now(@current_user.id, @updates_period_start.to_date.iso8601)
end

Then("the update preference {string} should be checked") do |label|
  expect(page).to have_checked_field(label)
end

Then("the update preference {string} should be unchecked") do |label|
  expect(page).to have_unchecked_field(label)
end

Then("{string} should be selected for call recap frequency") do |label|
  expect(page).to have_select("Recap frequency", selected: label)
end

Then("the call update {string} should appear once") do |label|
  expect(page).to have_css("[data-call-update]", exact_text: label, count: 1)
end

When("I submit an unsupported recap frequency") do
  page.driver.submit :patch, "/update_preferences", {
    update_preference: { recap_frequency: "hourly" }
  }
end

Then("the update preferences request should return {int}") do |status|
  expect(page.status_code).to eq(status)
end

Given("another user has a completed call called {string} with alerts enabled") do |title|
  @other_updates_user = User.new(
    first_name: "Other",
    last_name: "Caller",
    email: "other-updates-user@example.com",
    role: "user"
  )
  @other_updates_user.password = TEST_PASSWORD if @other_updates_user.respond_to?(:password=)
  @other_updates_user.save!

  UpdatePreference.create!(
    user_id: @other_updates_user.id,
    completed_calls: true,
    failed_calls: false,
    recap_frequency: "off"
  )

  @other_updates_call = create_finished_update_call(
    user: @other_updates_user,
    title: title,
    outcome: "completed",
    finished_at: Time.current
  )
end

When("the other user's completed call is processed for user updates") do
  PublishCallUpdateJob.perform_now(@other_updates_call.id)
end

Then("the other user should have a call update") do
  expect(UserUpdate.where(user_id: @other_updates_user.id).count).to eq(1)
end

Given("I have a completed call called {string} just after the weekly cutoff") do |title|
  create_finished_update_call(
    user: @current_user,
    title: title,
    outcome: "completed",
    finished_at: @updates_period_start + 1.week + 3.minutes
  )
end
