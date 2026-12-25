require "rails_helper"

RSpec.describe UsageRecorder do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) do
    User.create!(
      first_name: "Pat", last_name: "Lee", email: "pat@example.com",
      password: TEST_PASSWORD, subscription_tier: "free"
    )
  end
  let(:business) { BusinessContact.create!(business_name: "Con Edison", phone_number: "+18007526633", category: "Utilities") }
  let(:call_request) { CallRequest.create!(user: user, business: business, task_description: "Ask about my bill") }

  around { |example| travel_to(Time.zone.local(2026, 11, 26, 12)) { example.run } }

  def finished_call(duration)
    Call.create!(
      call_request_id: call_request.id, business_contact_id: business.id,
      start_time: 1.hour.ago, end_time: 1.hour.ago + duration.seconds, duration: duration, outcome_status: "completed"
    )
  end

  describe ".record_call_request" do
    it "counts one call request for the user in the current billing period" do
      record = described_class.record_call_request(call_request)

      expect(record).to have_attributes(
        user: user, metric: "call_request", quantity: 1, billing_period_start: Date.new(2026, 11, 1)
      )
    end

    it "uses a Pro user's subscription period" do
      user.update!(subscription_tier: "pro")
      Subscription.create!(
        user: user, plan_tier: "pro", status: "active", stripe_subscription_id: "sub_1",
        current_period_start: Date.new(2026, 11, 15), renewal_date: Date.new(2026, 12, 15)
      )

      expect(described_class.record_call_request(call_request).billing_period_start).to eq(Date.new(2026, 11, 15))
    end
  end

  describe ".record_call_minutes" do
    it "rounds a call's duration up to the next whole minute" do
      expect(described_class.record_call_minutes(finished_call(61)).quantity).to eq(2)
      expect(described_class.record_call_minutes(finished_call(245)).quantity).to eq(5)
    end

    it "counts an exact number of minutes without rounding up" do
      expect(described_class.record_call_minutes(finished_call(600)).quantity).to eq(10)
    end

    it "records zero minutes for a call that was not answered" do
      record = described_class.record_call_minutes(finished_call(0))

      expect(record.quantity).to eq(0)
    end

    it "links the minutes to the call and its user" do
      call = finished_call(120)

      expect(described_class.record_call_minutes(call)).to have_attributes(
        user: user, call: call, metric: "call_minutes", billing_period_start: Date.new(2026, 11, 1)
      )
    end

    it "treats a call with no duration as zero minutes" do
      call = Call.create!(call_request_id: call_request.id, outcome_status: "failed")

      expect(described_class.record_call_minutes(call).quantity).to eq(0)
    end
  end
end
