require "rails_helper"

RSpec.describe Subscription do
  let(:user) do
    User.create!(first_name: "Pat", last_name: "Lee", email: "pat@example.com", password: TEST_PASSWORD)
  end

  def build_subscription(**attributes)
    described_class.new(
      user: user,
      plan_tier: "pro",
      status: "active",
      stripe_customer_id: "cus_123",
      stripe_subscription_id: "sub_123",
      renewal_date: Date.new(2026, 12, 15),
      price: 15.00,
      **attributes
    )
  end

  describe "validations" do
    it "is valid with a Pro tier, an active status and Stripe ids" do
      expect(build_subscription).to be_valid
    end

    it "requires a user" do
      subscription = build_subscription(user: nil)

      expect(subscription).not_to be_valid
      expect(subscription.errors[:user]).to include("must exist")
    end

    it "rejects a plan tier that is not in config/plans.yml" do
      subscription = build_subscription(plan_tier: "enterprise")

      expect(subscription).not_to be_valid
      expect(subscription.errors[:plan_tier]).to include("is not included in the list")
    end

    it "rejects a status Stripe does not use for this app" do
      subscription = build_subscription(status: "paused")

      expect(subscription).not_to be_valid
      expect(subscription.errors[:status]).to include("is not included in the list")
    end

    it "accepts the active, past_due, incomplete and canceled statuses" do
      %w[active past_due incomplete canceled].each do |status|
        expect(build_subscription(status: status)).to be_valid
      end
    end

    it "requires a unique Stripe subscription id" do
      build_subscription.save!
      other_user = User.create!(first_name: "Sam", last_name: "Roe", email: "sam@example.com", password: TEST_PASSWORD)
      duplicate = build_subscription(user: other_user)

      expect(duplicate).not_to be_valid
      expect(duplicate.errors[:stripe_subscription_id]).to include("has already been taken")
    end

    it "is not set to cancel at the end of the period by default" do
      expect(described_class.new.cancel_at_period_end).to be(false)
    end
  end

  describe "#plan" do
    it "returns the Plan for its tier" do
      expect(build_subscription.plan.tier).to eq("pro")
    end
  end

  describe "#grants_pro?" do
    it "is true while Stripe is billing the subscription, including after a failed payment" do
      expect(build_subscription(status: "active")).to be_grants_pro
      expect(build_subscription(status: "past_due")).to be_grants_pro
    end

    it "is false while the first payment waits for confirmation, and once canceled" do
      expect(build_subscription(status: "incomplete")).not_to be_grants_pro
      expect(build_subscription(status: "canceled")).not_to be_grants_pro
    end
  end

  describe "#past_due?" do
    it "is true only when Stripe reported a failed payment" do
      expect(build_subscription(status: "past_due")).to be_past_due
      expect(build_subscription(status: "active")).not_to be_past_due
    end
  end
end

RSpec.describe User, "subscription" do
  let(:user) do
    User.create!(first_name: "Pat", last_name: "Lee", email: "pat@example.com", password: TEST_PASSWORD)
  end

  it "starts new accounts on the free tier" do
    expect(user.subscription_tier).to eq("free")
  end

  it "has one subscription" do
    subscription = Subscription.create!(
      user: user, plan_tier: "pro", status: "active", stripe_subscription_id: "sub_123"
    )

    expect(user.reload.subscription).to eq(subscription)
  end

  it "removes the subscription when the account is deleted" do
    Subscription.create!(user: user, plan_tier: "pro", status: "active", stripe_subscription_id: "sub_123")

    expect { user.destroy }.to change(Subscription, :count).by(-1)
  end

  describe "#plan" do
    it "is the Plan for the user's tier" do
      user.update!(subscription_tier: "pro")

      expect(user.plan.tier).to eq("pro")
    end
  end

  describe "#pro?" do
    it "is true only on the pro tier" do
      expect(user).not_to be_pro

      user.update!(subscription_tier: "pro")

      expect(user).to be_pro
    end
  end
end
