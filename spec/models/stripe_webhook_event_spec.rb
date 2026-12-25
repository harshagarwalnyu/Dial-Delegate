require "rails_helper"

RSpec.describe StripeWebhookEvent do
  it "requires the Stripe event id" do
    event = described_class.new(event_type: "customer.subscription.created")

    expect(event).not_to be_valid
    expect(event.errors[:stripe_event_id]).to include("can't be blank")
  end

  it "records each Stripe event id only once" do
    described_class.create!(stripe_event_id: "evt_1", event_type: "customer.subscription.created")
    duplicate = described_class.new(stripe_event_id: "evt_1", event_type: "customer.subscription.created")

    expect(duplicate).not_to be_valid
    expect(duplicate.errors[:stripe_event_id]).to include("has already been taken")
  end

  it "is protected by a unique index even when validations are skipped" do
    described_class.create!(stripe_event_id: "evt_1", event_type: "customer.subscription.created")

    expect {
      described_class.new(stripe_event_id: "evt_1", event_type: "customer.subscription.created").save!(validate: false)
    }.to raise_error(ActiveRecord::RecordNotUnique)
  end
end
