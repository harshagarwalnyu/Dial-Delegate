require "rails_helper"

RSpec.describe UsageRecord do
  let(:user) do
    User.create!(first_name: "Pat", last_name: "Lee", email: "pat@example.com", password: TEST_PASSWORD)
  end

  def build_record(**attributes)
    described_class.new(
      user: user, metric: "call_request", quantity: 1, billing_period_start: Date.new(2026, 11, 1), **attributes
    )
  end

  describe "validations" do
    it "is valid for a call request in a billing period" do
      expect(build_record).to be_valid
    end

    it "requires a user" do
      expect(build_record(user: nil)).not_to be_valid
    end

    it "only accepts the call_request and call_minutes metrics" do
      record = build_record(metric: "sms")

      expect(record).not_to be_valid
      expect(record.errors[:metric]).to include("is not included in the list")
    end

    it "rejects a negative quantity" do
      record = build_record(quantity: -1)

      expect(record).not_to be_valid
      expect(record.errors[:quantity]).to include("must be greater than or equal to 0")
    end

    it "accepts zero minutes for a call that was not answered" do
      expect(build_record(metric: "call_minutes", quantity: 0)).to be_valid
    end

    it "requires a whole-number quantity" do
      expect(build_record(quantity: 1.5)).not_to be_valid
    end

    it "requires the start of its billing period" do
      record = build_record(billing_period_start: nil)

      expect(record).not_to be_valid
      expect(record.errors[:billing_period_start]).to include("can't be blank")
    end
  end

  describe "append-only" do
    it "cannot be changed once saved" do
      record = build_record.tap(&:save!)

      expect { record.update!(quantity: 5) }.to raise_error(ActiveRecord::ReadOnlyRecord)
    end
  end

  describe "scopes" do
    it ".for_period returns only the records of that billing period" do
      november = build_record.tap(&:save!)
      build_record(billing_period_start: Date.new(2026, 10, 1)).save!

      expect(described_class.for_period(Date.new(2026, 11, 1))).to contain_exactly(november)
    end

    it ".metric returns only the records of that metric" do
      minutes = build_record(metric: "call_minutes", quantity: 4).tap(&:save!)
      build_record.save!

      expect(described_class.metric("call_minutes")).to contain_exactly(minutes)
    end
  end

  describe "User#usage_records" do
    it "lists the user's records and deletes them with the account" do
      build_record.save!

      expect(user.usage_records.count).to eq(1)
      expect { user.destroy }.to change(described_class, :count).by(-1)
    end
  end
end
