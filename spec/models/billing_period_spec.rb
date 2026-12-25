require "rails_helper"

RSpec.describe BillingPeriod do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) do
    User.create!(
      first_name: "Pat", last_name: "Lee", email: "pat@example.com",
      password: TEST_PASSWORD, subscription_tier: "free"
    )
  end

  def give_pro_subscription(starts_on:, renews_on:)
    user.update!(subscription_tier: "pro")
    Subscription.create!(
      user: user, plan_tier: "pro", status: "active", stripe_subscription_id: "sub_1",
      current_period_start: starts_on, renewal_date: renews_on
    )
  end

  context "for a free user" do
    subject(:period) { described_class.for(user, today: Date.new(2026, 11, 26)) }

    it "is the calendar month" do
      expect(period.starts_on).to eq(Date.new(2026, 11, 1))
      expect(period.ends_on).to eq(Date.new(2026, 11, 30))
    end

    it "resets on the first day of the next month" do
      expect(period.resets_on).to eq(Date.new(2026, 12, 1))
    end

    it "starts a new period on the first of the month" do
      december = described_class.for(user, today: Date.new(2026, 12, 1))

      expect(december.starts_on).to eq(Date.new(2026, 12, 1))
      expect(december.ends_on).to eq(Date.new(2026, 12, 31))
    end
  end

  context "for a pro user" do
    it "uses the start and renewal dates Stripe reported for the subscription" do
      give_pro_subscription(starts_on: Date.new(2026, 11, 15), renews_on: Date.new(2026, 12, 15))

      period = described_class.for(user, today: Date.new(2026, 11, 26))

      expect(period.starts_on).to eq(Date.new(2026, 11, 15))
      expect(period.ends_on).to eq(Date.new(2026, 12, 14))
      expect(period.resets_on).to eq(Date.new(2026, 12, 15))
    end

    it "keeps month-end periods exact instead of subtracting a month" do
      give_pro_subscription(starts_on: Date.new(2027, 1, 31), renews_on: Date.new(2027, 2, 28))

      period = described_class.for(user, today: Date.new(2027, 2, 20))

      expect(period.starts_on).to eq(Date.new(2027, 1, 31))
      expect(period.ends_on).to eq(Date.new(2027, 2, 27))
      expect(period.resets_on).to eq(Date.new(2027, 2, 28))
    end

    it "falls back to the calendar month when the subscription has no period dates" do
      user.update!(subscription_tier: "pro")

      period = described_class.for(user, today: Date.new(2026, 11, 26))

      expect(period.starts_on).to eq(Date.new(2026, 11, 1))
    end
  end

  it "uses today's date by default" do
    travel_to Time.zone.local(2026, 3, 10, 12) do
      expect(described_class.for(user).starts_on).to eq(Date.new(2026, 3, 1))
    end
  end

  describe "#include?" do
    it "is true for dates from the start to the end of the period" do
      period = described_class.for(user, today: Date.new(2026, 11, 26))

      expect(period).to include(Date.new(2026, 11, 1))
      expect(period).to include(Date.new(2026, 11, 30))
      expect(period).not_to include(Date.new(2026, 12, 1))
    end
  end
end
