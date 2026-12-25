require "rails_helper"

RSpec.describe "Call calendar scheduling", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  it "does not offer today's 3 PM slot after it has passed" do
    owner = User.create!(
      first_name: "Calendar",
      last_name: "Owner",
      email: "schedule@example.com",
      subscription_tier: "pro",
      password: TEST_PASSWORD
    )
    owner.integrations.create!(
      provider: "google_calendar",
      status: "connected",
      scopes: CallCalendarScheduling::BOOKING_SCOPES.join(" ")
    )
    call_request = owner.call_requests.create!(task_description: "Book an appointment")
    post "/session", params: { email: owner.email, password: TEST_PASSWORD }

    config = Rails.application.config.x
    previous_calendar = config.call_scheduling_calendar
    config.call_scheduling_calendar = double("calendar", busy_between: [])

    zone = Time.find_zone!("America/New_York")
    travel_to(zone.local(2030, 1, 8, 16)) do
      get schedule_call_request_path(call_request)

      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include('value="Schedule call"')
    end
  ensure
    config.call_scheduling_calendar = previous_calendar if config
  end
  {
    scheduled: [ "Already scheduled for Jan 9 at 3:00 PM", "This request is already scheduled" ],
    cancelled: [ "This request was cancelled", "This request was cancelled" ]
  }.each do |state, (page_message, booking_message)|
    it "explains why a #{state} request cannot be booked" do
      owner = User.create!(
        first_name: "Calendar",
        last_name: "Owner",
        email: "schedule@example.com",
        subscription_tier: "pro",
        password: TEST_PASSWORD
      )
      owner.integrations.create!(
        provider: "google_calendar",
        status: "connected",
        scopes: CallCalendarScheduling::BOOKING_SCOPES.join(" ")
      )
      zone = Time.find_zone!("America/New_York")
      slot = zone.local(2030, 1, 8, 15)
      call_request = owner.call_requests.create!(task_description: "Book an appointment")

      if state == :scheduled
        call_request.update!(scheduled_time: slot + 1.day, calendar_event_id: "existing-event")
      else
        call_request.update!(status: "cancelled")
      end

      post "/session", params: { email: owner.email, password: TEST_PASSWORD }

      config = Rails.application.config.x
      previous_calendar = config.call_scheduling_calendar
      config.call_scheduling_calendar = double("calendar", busy_between: [])

      travel_to(slot - 1.hour) do
        get schedule_call_request_path(call_request, date: slot.to_date.iso8601)

        expect(response.body).to include(page_message)
        expect(response.body).not_to include('value="Schedule call"')

        post book_schedule_call_request_path(call_request),
          params: { date: slot.to_date.iso8601, starts_at: slot.iso8601 }

        expect(request.flash[:alert]).to eq(booking_message)
      end
    ensure
      config.call_scheduling_calendar = previous_calendar if config
    end
  end
  {
    "a past slot" => [ 1.hour, 0 ],
    "a start time that differs from the offered slot" => [ -1.hour, 30.minutes ]
  }.each do |description, (clock_offset, submitted_offset)|
    it "rejects #{description} without creating a calendar event" do
      owner = User.create!(
        first_name: "Calendar",
        last_name: "Owner",
        email: "schedule@example.com",
        subscription_tier: "pro",
        password: TEST_PASSWORD
      )
      owner.integrations.create!(
        provider: "google_calendar",
        status: "connected",
        scopes: CallCalendarScheduling::BOOKING_SCOPES.join(" ")
      )
      call_request = owner.call_requests.create!(task_description: "Book an appointment")
      post "/session", params: { email: owner.email, password: TEST_PASSWORD }

      config = Rails.application.config.x
      previous_calendar = config.call_scheduling_calendar
      calendar = double("calendar", busy_between: [], create_event: "event-id")
      config.call_scheduling_calendar = calendar

      slot = Time.find_zone!("America/New_York").local(2030, 1, 8, 15)
      travel_to(slot + clock_offset) do
        post book_schedule_call_request_path(call_request),
          params: { date: slot.to_date.iso8601, starts_at: (slot + submitted_offset).iso8601 }

        expect(response).to have_http_status(:bad_request)
        expect(calendar).not_to have_received(:create_event)
        expect(call_request.reload.scheduled_time).to be_nil
      end
    ensure
      config.call_scheduling_calendar = previous_calendar if config
    end
  end
end
