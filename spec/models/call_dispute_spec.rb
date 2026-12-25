require "rails_helper"

RSpec.describe CallDispute, type: :model do
  let(:customer) { User.create!(password: TEST_PASSWORD, first_name: "Dana", last_name: "Customer", email: "dana@example.com", role: "user") }
  let(:employee) { User.create!(password: TEST_PASSWORD, first_name: "Erin", last_name: "Staff", email: "erin@example.com", role: "employee") }
  let(:call) { Call.create!(outcome_status: "completed") }

  def open_dispute
    CallDispute.create!(call: call, user: customer, reason: "Agent booked the wrong date")
  end

  describe "a new dispute" do
    it "starts open" do
      expect(open_dispute.status).to eq("open")
    end

    it "needs a reason" do
      dispute = CallDispute.new(call: call, user: customer, reason: "")

      expect(dispute).not_to be_valid
      expect(dispute.errors.full_messages).to include("Reason can't be blank")
    end

    it "needs the call and the user who raised it" do
      dispute = CallDispute.new(reason: "Wrong date")

      expect(dispute).not_to be_valid
      expect(dispute.errors.attribute_names).to include(:call, :user)
    end

    it "rejects a status that does not exist" do
      dispute = CallDispute.new(call: call, user: customer, reason: "Wrong date", status: "escalated")

      expect(dispute).not_to be_valid
      expect(dispute.errors.full_messages).to include("Status is not included in the list")
    end

    it "is the dispute of its call" do
      dispute = open_dispute

      expect(call.reload.call_dispute).to eq(dispute)
    end
  end

  describe "#resolve" do
    it "records who resolved it, the note and when" do
      dispute = open_dispute

      expect(dispute.resolve(by: employee, note: "Rebooked the flight for the correct date")).to be(true)

      dispute.reload
      expect(dispute.status).to eq("resolved")
      expect(dispute.resolved_by).to eq(employee)
      expect(dispute.resolution_note).to eq("Rebooked the flight for the correct date")
      expect(dispute.resolved_at).to be_within(5.seconds).of(Time.current)
    end

    it "refuses an empty resolution note and stays open" do
      dispute = open_dispute

      expect(dispute.resolve(by: employee, note: "  ")).to be(false)
      expect(dispute.errors.full_messages).to include("Resolution note can't be blank")
      expect(dispute.reload.status).to eq("open")
    end

    it "refuses to resolve from a copy loaded before someone else resolved it" do
      stale_copy = open_dispute
      CallDispute.find(stale_copy.id).resolve(by: employee, note: "Refunded the call minutes")

      expect { stale_copy.resolve(by: employee, note: "Rebooked the flight") }
        .to raise_error(ActiveRecord::StaleObjectError)
      expect(stale_copy.reload.resolution_note).to eq("Refunded the call minutes")
    end
  end
end
