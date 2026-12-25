require "rails_helper"

RSpec.describe Subscriptions::UsageLimiter do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) do
    User.create!(
      first_name: "Pat", last_name: "Lee", email: "pat@example.com",
      password: TEST_PASSWORD, subscription_tier: "free"
    )
  end

  around { |example| travel_to(Time.zone.local(2026, 11, 26, 12)) { example.run } }

  def use(call_requests: 0, call_minutes: 0)
    call_requests.times do
      UsageRecord.create!(user: user, metric: "call_request", quantity: 1, billing_period_start: Date.new(2026, 11, 1))
    end
    UsageRecord.create!(user: user, metric: "call_minutes", quantity: call_minutes, billing_period_start: Date.new(2026, 11, 1))
  end

  subject(:limiter) { described_class.new(user) }

  it "allows a new call request while both limits have room" do
    use(call_requests: 4, call_minutes: 29)

    expect(limiter).to be_allowed
    expect(limiter.message).to be_nil
  end

  it "blocks a new call request once the call request limit is reached" do
    use(call_requests: 5)

    expect(limiter).not_to be_allowed
    expect(limiter.message).to eq("You have reached your monthly limit of 5 call requests")
  end

  it "blocks a new call request once the call minute limit is reached" do
    use(call_requests: 3, call_minutes: 30)

    expect(limiter).not_to be_allowed
    expect(limiter.message).to eq("You have reached your monthly limit of 30 call minutes")
  end

  it "uses the Pro limits for a Pro user" do
    user.update!(subscription_tier: "pro")
    use(call_requests: 5, call_minutes: 30)

    expect(limiter).to be_allowed
  end
end
