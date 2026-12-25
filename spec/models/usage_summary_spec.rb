require "rails_helper"

RSpec.describe UsageSummary do
  let(:period) { BillingPeriod.new(starts_on: Date.new(2026, 11, 1), resets_on: Date.new(2026, 12, 1)) }
  let(:user) { create_user("pat@example.com") }

  def create_user(email, tier: "free")
    User.create!(first_name: "Pat", last_name: "Lee", email: email, password: TEST_PASSWORD, subscription_tier: tier)
  end

  def use(account, call_requests: 0, call_minutes: 0, period_start: period.starts_on)
    call_requests.times do
      UsageRecord.create!(user: account, metric: "call_request", quantity: 1, billing_period_start: period_start)
    end
    UsageRecord.create!(user: account, metric: "call_minutes", quantity: call_minutes, billing_period_start: period_start)
  end

  def summary
    described_class.new(user, period: period)
  end

  describe "usage against the plan's limits" do
    it "adds up the call requests and minutes used this period" do
      use(user, call_requests: 2, call_minutes: 12)

      expect(summary.call_requests).to have_attributes(used: 2, limit: 5, remaining: 3)
      expect(summary.call_minutes).to have_attributes(used: 12, limit: 30, remaining: 18)
    end

    it "uses the Pro limits for a Pro user" do
      user.update!(subscription_tier: "pro")

      expect(summary.call_requests.limit).to eq(100)
      expect(summary.call_minutes.limit).to eq(600)
    end

    it "ignores usage from another billing period" do
      use(user, call_requests: 4, call_minutes: 25, period_start: Date.new(2026, 10, 1))
      use(user, call_requests: 1, call_minutes: 5)

      expect(summary.call_requests.used).to eq(1)
      expect(summary.call_minutes.used).to eq(5)
    end

    it "ignores other users' usage" do
      use(create_user("other@example.com"), call_requests: 4, call_minutes: 20)
      use(user, call_requests: 1, call_minutes: 3)

      expect(summary.call_requests.used).to eq(1)
      expect(summary.call_minutes.used).to eq(3)
    end

    it "is zero for a user with no usage" do
      expect(summary.call_requests.used).to eq(0)
      expect(summary.call_minutes.used).to eq(0)
      expect(summary.calls_placed?).to be(false)
    end
  end

  describe "a metric's meter" do
    it "reports the whole percentage used" do
      use(user, call_requests: 4, call_minutes: 10)

      expect(summary.call_requests.percent_used).to eq(80)
      expect(summary.call_minutes.percent_used).to eq(33)
    end

    it "never shows a negative remainder or more than 100%" do
      use(user, call_minutes: 32)

      expect(summary.call_minutes).to have_attributes(used: 32, remaining: 0, percent_used: 100)
    end

    it "is near the limit from 80% until the limit is reached" do
      use(user, call_requests: 4)

      expect(summary.call_requests).to be_near_limit
      expect(summary.call_requests).not_to be_at_limit
    end

    it "is at the limit, not near it, once every unit is used" do
      use(user, call_requests: 5)

      expect(summary.call_requests).to be_at_limit
      expect(summary.call_requests).not_to be_near_limit
    end

    it "is neither near nor at the limit below 80%" do
      use(user, call_requests: 3)

      expect(summary.call_requests).not_to be_near_limit
      expect(summary.call_requests).not_to be_at_limit
    end
  end

  describe "#limit_reached_message" do
    it "is nil while both limits have room" do
      use(user, call_requests: 4, call_minutes: 29)

      expect(summary.limit_reached_message).to be_nil
    end

    it "names the call request limit when it is reached" do
      use(user, call_requests: 5, call_minutes: 14)

      expect(summary.limit_reached_message).to eq("You have reached your monthly limit of 5 call requests")
    end

    it "names the call minute limit when only minutes are used up" do
      use(user, call_requests: 3, call_minutes: 30)

      expect(summary.limit_reached_message).to eq("You have reached your monthly limit of 30 call minutes")
    end
  end

  describe "#breakdown" do
    it "lists each call this period with its business, date and minutes, oldest first" do
      business = BusinessContact.create!(business_name: "Con Edison", phone_number: "+18007526633", category: "Utilities")
      request = CallRequest.create!(user: user, business: business, task_description: "Ask about my bill")
      late = Call.create!(call_request: request, business_contact: business, start_time: Time.zone.local(2026, 11, 10, 10))
      early = Call.create!(call_request: request, business_contact: business, start_time: Time.zone.local(2026, 11, 3, 10))
      UsageRecord.create!(user: user, call: late, metric: "call_minutes", quantity: 10, billing_period_start: period.starts_on)
      UsageRecord.create!(user: user, call: early, metric: "call_minutes", quantity: 5, billing_period_start: period.starts_on)

      expect(summary.breakdown.map { |row| [ row.business_name, row.date, row.minutes ] }).to eq([
        [ "Con Edison", Date.new(2026, 11, 3), 5 ],
        [ "Con Edison", Date.new(2026, 11, 10), 10 ]
      ])
    end
  end
end
