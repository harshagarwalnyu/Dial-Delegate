# Step definitions for features/10_UsageDashboard.feature.
#
# Usage data: the dashboard reads the append-only UsageRecords table
# (spec 2.8). Most steps write those rows directly. Steps that describe real
# calls go through UsageRecorder, the service the app uses when a call request
# is created and when the telephony provider reports that a call ended, so the
# "round up to whole minutes" rule is tested in the app, not in the steps.
#
# Dates: "today is ..." freezes the clock at noon on that day, so billing
# periods are the same no matter when the suite runs.
#
# View contract: each meter has data-usage-meter="call_requests" or
# "call_minutes" with aria-valuenow set to the percentage used (capped at
# 100), and the per-call breakdown table has a data-usage-breakdown attribute.

World(ActiveSupport::Testing::TimeHelpers)

USAGE_METERS = {
  "call requests" => "call_requests",
  "call minutes" => "call_minutes"
}.freeze

After do
  travel_back
end

def freeze_date(date)
  travel_back
  travel_to Time.zone.parse("#{date} 12:00")
end

# Free users are billed by calendar month; a Pro user's period comes from
# the "my Pro billing period started on" steps.
def current_billing_period_start
  @billing_period_start || Time.zone.today.beginning_of_month
end

# Stores both period boundaries on the subscription, the way Stripe reports
# them (current_period_start and current_period_end), so the app never has to
# work out the start by subtracting a month from the renewal date.
def start_pro_billing_period(starts_on, renews_on)
  @billing_period_start = starts_on
  Subscription.create!(
    user: @current_user,
    plan_tier: "pro",
    status: "active",
    stripe_customer_id: "cus_test_#{@current_user.id}",
    stripe_subscription_id: "sub_test_#{@current_user.id}",
    current_period_start: starts_on,
    renewal_date: renews_on,
    price: 15.00
  )
end

def record_usage(user, call_requests:, call_minutes:, period_start:, recorded_on: period_start)
  recorded_at = recorded_on.in_time_zone.change(hour: 12)

  call_requests.times do
    UsageRecord.create!(
      user_id: user.id, metric: "call_request", quantity: 1,
      billing_period_start: period_start, created_at: recorded_at
    )
  end

  if call_minutes.positive?
    UsageRecord.create!(
      user_id: user.id, metric: "call_minutes", quantity: call_minutes,
      billing_period_start: period_start, created_at: recorded_at
    )
  end

  @usage_record_count = UsageRecord.where(user_id: @current_user.id).count if @current_user
end

def usage_breakdown_row(business_name)
  find("[data-usage-breakdown]").find("tr", text: business_name)
end

# ---------- Dates and billing periods ----------

Given("today is {string}") do |date|
  freeze_date(date)
end

When("the date changes to {string}") do |date|
  travel_back
  freeze_date(date)
end

Given("my Pro billing period started on {string}") do |date|
  starts_on = Date.parse(date)
  start_pro_billing_period(starts_on, starts_on.next_month)
end

Given("my Pro billing period started on {string} and renews on {string}") do |start_date, renewal_date|
  start_pro_billing_period(Date.parse(start_date), Date.parse(renewal_date))
end

# ---------- Recorded usage ----------

Given("I have used {int} call request(s) and {int} call minute(s) this billing period") do |call_requests, call_minutes|
  record_usage(@current_user, call_requests: call_requests, call_minutes: call_minutes,
               period_start: current_billing_period_start)
end

Given("I used {int} call request(s) and {int} call minute(s) in the previous billing period") do |call_requests, call_minutes|
  record_usage(@current_user, call_requests: call_requests, call_minutes: call_minutes,
               period_start: current_billing_period_start.prev_month)
end

Given("I used {int} call request(s) and {int} call minute(s) on {string}, in the previous billing period") do |call_requests, call_minutes, date|
  record_usage(@current_user, call_requests: call_requests, call_minutes: call_minutes,
               period_start: current_billing_period_start.prev_month, recorded_on: Date.parse(date))
end

Given("another user has used {int} call request(s) and {int} call minute(s) this billing period") do |call_requests, call_minutes|
  other_user = User.create!(
    first_name: "Other",
    last_name: "Caller",
    email: "other.caller@example.com",
    password: TEST_PASSWORD,
    role: "user",
    subscription_tier: "free"
  )
  record_usage(other_user, call_requests: call_requests, call_minutes: call_minutes,
               period_start: current_billing_period_start)
end

Given("I placed these calls this billing period:") do |table|
  table.hashes.each_with_index do |row, index|
    business = BusinessContact.find_or_create_by!(business_name: row["business"]) do |contact|
      contact.phone_number = "+1800555#{format('%04d', index)}"
      contact.category = "Customer service"
    end
    started_at = Time.zone.parse("#{row['date']} 10:00")
    duration = row["duration_seconds"].to_i

    call_request = CallRequest.create!(
      user_id: @current_user.id,
      business_id: business.id,
      task_description: "Call #{business.business_name}",
      status: "completed",
      created_at: started_at
    )
    UsageRecorder.record_call_request(call_request)

    call = Call.create!(
      call_request_id: call_request.id,
      business_contact_id: business.id,
      phone_number_dialed: business.phone_number,
      start_time: started_at,
      end_time: started_at + duration.seconds,
      duration: duration,
      outcome_status: row["outcome"]
    )
    UsageRecorder.record_call_minutes(call)
  end

  @usage_record_count = UsageRecord.where(user_id: @current_user.id).count
end

# ---------- Assertions ----------

Then("the usage breakdown should list {string} on {string} with {int} minute(s)") do |business_name, date, minutes|
  row = usage_breakdown_row(business_name)
  expect(row).to have_content(date)
  expect(row).to have_content("#{minutes} min")
end

Then(/^the (call requests|call minutes) meter should be at (\d+)%$/) do |metric, percent|
  meter = USAGE_METERS.fetch(metric)
  expect(page).to have_css("[data-usage-meter='#{meter}'][role='progressbar'][aria-valuenow='#{percent}']")
end

Then("no new usage should be recorded for me") do
  expect(UsageRecord.where(user_id: @current_user.id).count).to eq(@usage_record_count)
end
