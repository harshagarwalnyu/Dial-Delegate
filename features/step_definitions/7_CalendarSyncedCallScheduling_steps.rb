class FakeCallSchedulingCalendar
  attr_reader :busy_ranges, :created_events
  attr_accessor :creation_fails

  def initialize
    @busy_ranges = []
    @created_events = []
  end

  def busy_between(starts_at:, ends_at:)
    busy_ranges.select { |range| range.begin < ends_at && starts_at < range.end }
  end

  def create_event(starts_at:, ends_at:, title:)
    raise CallCalendarScheduling::ProviderUnavailable if creation_fails

    id = "test-calendar-event-#{created_events.size + 1}"
    created_events << { id: id, starts_at: starts_at, ends_at: ends_at, title: title }
    id
  end
end

Before("@call_calendar_scheduling") do
  @previous_call_scheduling_calendar = Rails.application.config.x.call_scheduling_calendar
  @call_scheduling_calendar = FakeCallSchedulingCalendar.new
  Rails.application.config.x.call_scheduling_calendar = @call_scheduling_calendar
  @call_scheduling_zone = Time.find_zone!("America/New_York")
  @call_scheduling_date = @call_scheduling_zone.today + 2.days
end

After("@call_calendar_scheduling") do
  Rails.application.config.x.call_scheduling_calendar = @previous_call_scheduling_calendar
end

def call_scheduling_time(clock)
  @call_scheduling_zone.parse("#{@call_scheduling_date.iso8601} #{clock}")
end

def call_scheduling_slot_label(clock)
  call_scheduling_time(clock).strftime("%-I:%M %p")
end

def create_scheduling_call_request
  @scheduling_call_request = CallRequest.create!(
    user_id: @current_user.id,
    task_description: "Confirm my appointment",
    status: "pending"
  )
end

def connect_call_scheduling_calendar(scopes: %w[
  https://www.googleapis.com/auth/calendar.events
  https://www.googleapis.com/auth/calendar.freebusy
])
  Integration.create!(
    user_id: @current_user.id,
    provider: "google_calendar",
    account_email: "scheduling-test@example.com",
    scopes: scopes.join(" "),
    access_token: "test-calendar-access-token",
    refresh_token: "test-calendar-refresh-token",
    expires_at: 1.hour.from_now,
    status: "connected"
  )
end

Given("my calendar scheduling account is on the {string} plan") do |tier|
  @current_user.update!(subscription_tier: tier)
end

Given("I have a call request with a connected scheduling calendar") do
  connect_call_scheduling_calendar
  create_scheduling_call_request
end

Given("I have an unscheduled call request without a connected calendar") do
  create_scheduling_call_request
end

Given("I have a call request already synced at {string}") do |clock|
  connect_call_scheduling_calendar
  create_scheduling_call_request
  starts_at = call_scheduling_time(clock)
  event_id = @call_scheduling_calendar.create_event(
    starts_at: starts_at,
    ends_at: starts_at + 30.minutes,
    title: @scheduling_call_request.task_description
  )
  @scheduling_call_request.update!(scheduled_time: starts_at, calendar_event_id: event_id)
end

Given(/^my scheduling calendar (?:is|becomes) busy from "([^"]+)" to "([^"]+)"$/) do |start_clock, end_clock|
  starts_at = call_scheduling_time(start_clock)
  ends_at = call_scheduling_time(end_clock)
  @call_scheduling_calendar.busy_ranges << (starts_at...ends_at)
end

Given("the scheduling calendar provider cannot create events") do
  @call_scheduling_calendar.creation_fails = true
end

When(/^I open calendar scheduling for (?:my request|the call request)$/) do
  visit "/call_requests/#{@scheduling_call_request.id}/schedule?date=#{@call_scheduling_date.iso8601}"
end

When("I choose the calendar slot at {string}") do |clock|
  choose call_scheduling_slot_label(clock)
end

When("the scheduling provider moves the linked event to {string}") do |clock|
  event = @call_scheduling_calendar.created_events.fetch(0)
  starts_at = call_scheduling_time(clock)
  event.merge!(starts_at: starts_at, ends_at: starts_at + 30.minutes)
  CallCalendarScheduling.apply_provider_change!(event_id: event.fetch(:id), starts_at: starts_at)
end

When("I reopen my scheduled call request") do
  visit call_request_path(@scheduling_call_request)
end

Then("I should see an available calendar slot at {string}") do |clock|
  expect(page).to have_field(call_scheduling_slot_label(clock), type: "radio", disabled: false)
end

Then("I should not see an available calendar slot at {string}") do |clock|
  expect(page).not_to have_field(call_scheduling_slot_label(clock), type: "radio", disabled: false)
end

Then("the call request should be scheduled at {string}") do |clock|
  expect(@scheduling_call_request.reload.scheduled_time).to eq(call_scheduling_time(clock))
end

Then("the call request should remain unscheduled") do
  expect(@scheduling_call_request.reload.scheduled_time).to be_nil
end

Then("my scheduling calendar should have {int} created event(s)") do |count|
  expect(@call_scheduling_calendar.created_events.size).to eq(count)
end

Then("I should see a(n) {string} link for scheduling") do |label|
  expect(page).to have_link(label)
end

Given("I have a call request with a read-only scheduling calendar") do
  connect_call_scheduling_calendar(
    scopes: [ "https://www.googleapis.com/auth/calendar.readonly" ]
  )
  create_scheduling_call_request
end

Given("another user owns the call request") do
  owner = User.new(
    first_name: "Calendar",
    last_name: "Owner",
    email: "other-calendar-owner@example.com",
    role: "user",
    subscription_tier: "pro"
  )
  owner.password = TEST_PASSWORD if owner.respond_to?(:password=)
  owner.save!

  @scheduling_call_request.update!(user_id: owner.id)
end

Then("the calendar scheduling page should return {int}") do |status|
  expect(page.status_code).to eq(status)
end

Then("the call request should be linked to the created calendar event") do
  event = @call_scheduling_calendar.created_events.fetch(0)
  expect(@scheduling_call_request.reload.calendar_event_id).to eq(event.fetch(:id))
end

Then("the created calendar event should run from {string} to {string}") do |start_clock, end_clock|
  event = @call_scheduling_calendar.created_events.fetch(0)
  expect(event.fetch(:starts_at)).to eq(call_scheduling_time(start_clock))
  expect(event.fetch(:ends_at)).to eq(call_scheduling_time(end_clock))
end
