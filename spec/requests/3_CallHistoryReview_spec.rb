require "rails_helper"

RSpec.describe "Call History Review", type: :request do
  let(:user) { User.create!(first_name: "Me", last_name: "Tester", email: "me@example.com", password: TEST_PASSWORD) }

  before do
    post session_path, params: { email: user.email, password: TEST_PASSWORD }
  end

  describe "GET /call_requests?q=" do
    before do
      dentist = CallRequest.create!(user: user, task_description: "Book a dentist appointment", status: "completed")
      dentist.calls.create!(transcript: "Business: Your confirmation number is CONF-12345.")
      CallRequest.create!(user: user, task_description: "Cancel gym membership", status: "completed")
    end

    it "lists only the call requests matching the keyword" do
      get call_requests_path(q: "CONF-12345")

      expect(response.body).to include("Book a dentist appointment")
      expect(response.body).not_to include("Cancel gym membership")
    end

    it "says no call requests match when the search finds nothing" do
      get call_requests_path(q: "XYZ-99999")

      expect(response.body).to include("No call requests match")
      expect(response.body).not_to include("You have no call requests")
    end

    context "when more than 25 call requests match" do
      before do
        30.times { |i| CallRequest.create!(user: user, task_description: "Dentist visit #{i + 1}") }
      end

      it "keeps the keyword in the next and previous page links" do
        get call_requests_path(q: "Dentist")
        expect(response.body).to include(CGI.escapeHTML(call_requests_path(page: 2, q: "Dentist")))

        get call_requests_path(page: 2, q: "Dentist")
        expect(response.body).to include(CGI.escapeHTML(call_requests_path(page: 1, q: "Dentist")))
      end
    end
  end

  describe "GET /call_requests/:id" do
    it "shows the outcome summary of a finished call request" do
      call_request = CallRequest.create!(user: user, task_description: "Book a dentist appointment",
                                         status: "completed", outcome_summary: "Appointment booked for Dec 3, 2pm")

      get call_request_path(call_request)

      expect(response.body).to include("Appointment booked for Dec 3, 2pm")
    end

    it "does not show an outcome summary while the call request is in progress" do
      call_request = CallRequest.create!(user: user, task_description: "Renew passport",
                                         status: "in_progress", outcome_summary: "Passport renewed")

      get call_request_path(call_request)

      expect(response.body).not_to include("Passport renewed")
      expect(response.body).not_to include('class="outcome_summary"')
    end

    it "links each call attempt to its transcript" do
      call_request = CallRequest.create!(user: user, task_description: "Book a dentist appointment", status: "completed")
      call = call_request.calls.create!(start_time: Time.zone.parse("2026-11-20 10:00"),
                                        end_time: Time.zone.parse("2026-11-20 10:05"),
                                        outcome_status: "connected")

      get call_request_path(call_request)

      expect(response.body).to include("View transcript")
      expect(response.body).to include(call_request_call_path(call_request, call))
    end
  end

  describe "GET /call_requests/:call_request_id/calls/:id" do
    it "shows each line of the transcript with its speaker" do
      call_request = CallRequest.create!(user: user, task_description: "Book a dentist appointment", status: "completed")
      call = call_request.calls.create!(start_time: Time.zone.parse("2026-11-20 10:00"),
                                        end_time: Time.zone.parse("2026-11-20 10:05"),
                                        outcome_status: "connected",
                                        transcript: "Agent: Hi, I would like to book a cleaning.\nBusiness: Sure, does Dec 3 at 2pm work?")

      get call_request_call_path(call_request, call)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Agent: Hi, I would like to book a cleaning.")
      expect(response.body).to include("Business: Sure, does Dec 3 at 2pm work?")
    end

    it "says no transcript is available when the call attempt has none" do
      call_request = CallRequest.create!(user: user, task_description: "Renew passport", status: "in_progress")
      call = call_request.calls.create!(start_time: Time.zone.parse("2026-11-20 10:00"),
                                        end_time: Time.zone.parse("2026-11-20 10:01"),
                                        outcome_status: "no_answer")

      get call_request_call_path(call_request, call)

      expect(response.body).to include("No transcript available")
    end

    context "when the call attempt belongs to another user's call request" do
      it "returns not found" do
        other_user = User.create!(first_name: "Other", last_name: "Tester", email: "other@example.com", password: TEST_PASSWORD)
        other_request = CallRequest.create!(user: other_user, task_description: "Cancel gym membership", status: "completed")
        call = other_request.calls.create!(start_time: Time.zone.parse("2026-11-20 10:00"),
                                           end_time: Time.zone.parse("2026-11-20 10:05"),
                                           outcome_status: "connected",
                                           transcript: "Business: Membership cancelled.")

        get call_request_call_path(other_request, call)

        expect(response).to have_http_status(:not_found)
      end
    end
  end
end
