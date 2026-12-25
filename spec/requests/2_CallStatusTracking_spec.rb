require "rails_helper"

RSpec.describe "Call Status Tracking", type: :request do
  let(:user) { User.create!(first_name: "Me", last_name: "Tester", email: "me@example.com", password: TEST_PASSWORD) }
  let(:other_user) { User.create!(first_name: "Other", last_name: "Tester", email: "other@example.com", password: TEST_PASSWORD) }

  before do
    post session_path, params: { email: user.email, password: TEST_PASSWORD }
  end

  describe "GET /call_requests" do
    it "says the user has no call requests when they have none" do
      get call_requests_path

      expect(response.body).to include("You have no call requests")
    end

    it "lists each call request with a readable status" do
      CallRequest.create!(user: user, task_description: "Book a dentist appointment", status: "in_progress")

      get call_requests_path

      expect(response.body).to include("Book a dentist appointment")
      expect(response.body).to include("In progress")
      expect(response.body).not_to include("in_progress")
    end

    context "when the user has more than 25 call requests" do
      before do
        30.times { |i| CallRequest.create!(user: user, task_description: "Call request #{i + 1}") }
      end

      it "shows the first 25 with a link to the next page" do
        get call_requests_path

        expect(response.body.scan('class="call_request"').size).to eq(25)
        expect(response.body).to include("Next page")
      end

      it "shows the rest on the next page without another next link" do
        get call_requests_path(page: 2)

        expect(response.body.scan('class="call_request"').size).to eq(5)
        expect(response.body).to include("Call request 30")
        expect(response.body).not_to include("Next page")
      end

      it "links back to the previous page from page 2 but not from page 1" do
        get call_requests_path
        expect(response.body).not_to include("Previous page")

        get call_requests_path(page: 2)
        expect(response.body).to include("Previous page")
        expect(response.body).to include(%(href="#{call_requests_path(page: 1)}"))
      end
    end

    context "when asking for another user's call requests" do
      it "returns not found" do
        CallRequest.create!(user: other_user, task_description: "Renew passport")

        get call_requests_path(user_id: other_user.id)

        expect(response).to have_http_status(:not_found)
        expect(response.body).not_to include("Renew passport")
      end
    end
  end

  describe "GET /call_requests/:id" do
    it "shows the task description and a readable status" do
      call_request = CallRequest.create!(user: user, task_description: "Book a dentist appointment", status: "in_progress")

      get call_request_path(call_request)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Book a dentist appointment")
      expect(response.body).to include("In progress")
    end

    it "shows each call attempt's start time, end time and outcome" do
      call_request = CallRequest.create!(user: user, task_description: "Book a dentist appointment", status: "completed")
      call_request.calls.create!(start_time: Time.zone.parse("2026-11-20 10:00"),
                                 end_time: Time.zone.parse("2026-11-20 10:05"),
                                 outcome_status: "no_answer")

      get call_request_path(call_request)

      expect(response.body).to include("10:00 AM")
      expect(response.body).to include("10:05 AM")
      expect(response.body).to include("No answer")
    end

    it "shows the start time and 'In progress' for an attempt that hasn't ended" do
      call_request = CallRequest.create!(user: user, task_description: "Book a dentist appointment", status: "in_progress")
      call_request.calls.create!(start_time: Time.zone.parse("2026-11-20 10:00"))

      get call_request_path(call_request)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("10:00 AM - In progress")
    end

    it "says there are no call attempts yet when none have been made" do
      call_request = CallRequest.create!(user: user, task_description: "Renew passport")

      get call_request_path(call_request)

      expect(response.body).to include("No call attempts yet")
    end

    context "when the call request belongs to another user" do
      it "returns not found" do
        other_request = CallRequest.create!(user: other_user, task_description: "Cancel gym membership")

        get call_request_path(other_request)

        expect(response).to have_http_status(:not_found)
      end
    end

    context "when the call request does not exist" do
      it "returns not found" do
        get call_request_path(id: 999_999)

        expect(response).to have_http_status(:not_found)
      end
    end
  end
end
