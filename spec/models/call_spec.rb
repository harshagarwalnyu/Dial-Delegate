require "rails_helper"

RSpec.describe Call, type: :model do
  describe ".needs_review" do
    let(:customer) { User.create!(password: TEST_PASSWORD, first_name: "Dana", last_name: "Customer", email: "dana@example.com", role: "user") }
    let(:employee) { User.create!(password: TEST_PASSWORD, first_name: "Erin", last_name: "Staff", email: "erin@example.com", role: "employee") }

    def call_with(outcome)
      Call.create!(outcome_status: outcome)
    end

    def dispute(call)
      CallDispute.create!(call: call, user: customer, reason: "Agent booked the wrong date")
    end

    it "includes failed calls" do
      failed = call_with("failed")

      expect(Call.needs_review).to contain_exactly(failed)
    end

    it "includes completed calls with an open dispute" do
      disputed = call_with("completed")
      dispute(disputed)

      expect(Call.needs_review).to contain_exactly(disputed)
    end

    it "leaves out completed calls without a dispute" do
      call_with("completed")

      expect(Call.needs_review).to be_empty
    end

    it "leaves out completed calls whose dispute was resolved" do
      resolved = call_with("completed")
      dispute(resolved).resolve(by: employee, note: "Rebooked the flight")

      expect(Call.needs_review).to be_empty
    end

    it "lists a failed call with an open dispute only once" do
      both = call_with("failed")
      dispute(both)

      expect(Call.needs_review.to_a).to eq([ both ])
    end
  end
end
