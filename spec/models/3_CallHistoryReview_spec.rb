require "rails_helper"

RSpec.describe CallRequest, type: :model do
  let(:user) { User.create!(first_name: "Me", last_name: "Tester", email: "me@example.com", password: TEST_PASSWORD) }

  describe "#finished?" do
    it "is true once the request is completed, failed or cancelled" do
      %w[completed failed cancelled].each do |status|
        expect(CallRequest.new(user: user, task_description: "x", status: status)).to be_finished
      end
    end

    it "is false while the request is pending or in progress" do
      %w[pending in_progress].each do |status|
        expect(CallRequest.new(user: user, task_description: "x", status: status)).not_to be_finished
      end
    end
  end

  describe ".search" do
    it "finds call requests whose call transcripts contain the keyword" do
      dentist = CallRequest.create!(user: user, task_description: "Book a dentist appointment")
      dentist.calls.create!(transcript: "Business: Your confirmation number is CONF-12345.")
      gym = CallRequest.create!(user: user, task_description: "Cancel gym membership")
      gym.calls.create!(transcript: "Business: Your membership is cancelled.")

      expect(CallRequest.search("CONF-12345")).to contain_exactly(dentist)
    end

    it "finds call requests whose task description contains the keyword, even with no calls" do
      dentist = CallRequest.create!(user: user, task_description: "Book a dentist appointment")
      CallRequest.create!(user: user, task_description: "Cancel gym membership")

      expect(CallRequest.search("dentist")).to contain_exactly(dentist)
    end

    it "returns every call request for a blank keyword" do
      dentist = CallRequest.create!(user: user, task_description: "Book a dentist appointment")
      gym = CallRequest.create!(user: user, task_description: "Cancel gym membership")

      expect(CallRequest.search(nil)).to contain_exactly(dentist, gym)
      expect(CallRequest.search("")).to contain_exactly(dentist, gym)
    end
  end
end
