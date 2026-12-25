require "rails_helper"

RSpec.describe CallRequest do
  let(:user) { User.create!(first_name: "Me", last_name: "Tester", email: "me@example.com", password: TEST_PASSWORD) }

  describe "validations" do
    it "is invalid without a user" do
      call_request = CallRequest.new(task_description: "Book a dentist appointment")

      expect(call_request).not_to be_valid
      expect(call_request.errors[:user]).to include("must exist")
    end

    it "is invalid without a task description" do
      call_request = CallRequest.new(user: user, task_description: "")

      expect(call_request).not_to be_valid
      expect(call_request.errors[:task_description]).to include("can't be blank")
    end
  end

  describe "status" do
    it "defaults to pending when no status is given" do
      call_request = CallRequest.create!(user: user, task_description: "Book a dentist appointment")

      expect(call_request.status).to eq("pending")
    end

    it "is invalid with a status that is not a known status" do
      call_request = CallRequest.new(user: user, task_description: "Book a dentist appointment", status: "bogus")

      expect(call_request).not_to be_valid
      expect(call_request.errors[:status]).to include("is not included in the list")
    end
  end

  describe "#status_label" do
    {
      "pending" => "Pending",
      "in_progress" => "In progress",
      "completed" => "Completed",
      "cancelled" => "Cancelled",
      "failed" => "Failed"
    }.each do |status, label|
      it "shows #{status} as \"#{label}\"" do
        call_request = CallRequest.new(user: user, task_description: "Book a dentist appointment", status: status)

        expect(call_request.status_label).to eq(label)
      end
    end
  end

  describe "#calls" do
    it "lists call attempts in the order they started" do
      call_request = CallRequest.create!(user: user, task_description: "Return a package")
      retry_call = call_request.calls.create!(start_time: Time.zone.parse("2026-11-20 14:00"))
      first_call = call_request.calls.create!(start_time: Time.zone.parse("2026-11-20 10:00"))

      expect(call_request.calls).to eq([ first_call, retry_call ])
    end
  end
end

RSpec.describe Call do
  describe "#call_request" do
    it "returns the call request the call was made for" do
      user = User.create!(first_name: "Me", last_name: "Tester", email: "me@example.com", password: TEST_PASSWORD)
      call_request = CallRequest.create!(user: user, task_description: "Book a dentist appointment")
      call = call_request.calls.create!(start_time: Time.current)

      expect(call.call_request).to eq(call_request)
    end
  end
end

RSpec.describe User do
  describe "#call_requests" do
    it "returns only the call requests that belong to the user" do
      user = User.create!(first_name: "Me", last_name: "Tester", email: "me@example.com", password: TEST_PASSWORD)
      other_user = User.create!(first_name: "Other", last_name: "Tester", email: "other@example.com", password: TEST_PASSWORD)
      mine = CallRequest.create!(user: user, task_description: "Book a dentist appointment")
      CallRequest.create!(user: other_user, task_description: "Cancel gym membership")

      expect(user.call_requests).to eq([ mine ])
    end
  end
end
