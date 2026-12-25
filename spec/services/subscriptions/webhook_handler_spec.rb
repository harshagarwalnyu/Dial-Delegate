require "rails_helper"
require "support/stripe_webhook_helpers"

RSpec.describe Subscriptions::WebhookHandler do
  include StripeWebhookHelpers

  let(:user) do
    User.create!(
      first_name: "Pat", last_name: "Lee", email: "pat@example.com",
      password: TEST_PASSWORD, subscription_tier: "free"
    )
  end

  let(:stripe) { instance_double(StripeClient) }

  def handle(payload, signature: stripe_signature(payload), secret: webhook_secret)
    described_class.new(payload: payload, signature: signature, secret: secret, stripe_client: stripe).call
  end

  describe "signature verification" do
    let(:payload) { stripe_subscription_payload(type: "customer.subscription.created", user: user) }

    it "rejects an event signed with a different secret" do
      expect { handle(payload, signature: stripe_signature(payload, secret: "whsec_forged")) }
        .to raise_error(described_class::InvalidSignatureError)
      expect(user.reload.subscription_tier).to eq("free")
    end

    it "rejects an event with no signature" do
      expect { handle(payload, signature: nil) }.to raise_error(described_class::InvalidSignatureError)
    end

    it "rejects every event when no webhook secret is configured" do
      expect { handle(payload, secret: nil) }.to raise_error(described_class::InvalidSignatureError)
    end

    it "rejects a correctly signed event that is too old to be trusted" do
      old_signature = stripe_signature(payload, timestamp: 1.hour.ago.to_i)

      expect { handle(payload, signature: old_signature) }.to raise_error(described_class::InvalidSignatureError)
    end
  end

  describe "customer.subscription.created" do
    it "moves the user to Pro and stores the Stripe subscription" do
      expect(handle(stripe_subscription_payload(type: "customer.subscription.created", user: user))).to eq(:processed)

      subscription = user.reload.subscription
      expect(user.subscription_tier).to eq("pro")
      expect(subscription).to have_attributes(
        plan_tier: "pro",
        status: "active",
        stripe_customer_id: "cus_#{user.id}",
        stripe_subscription_id: "sub_#{user.id}",
        renewal_date: Date.new(2026, 12, 15),
        price: BigDecimal("15.00"),
        cancel_at_period_end: false,
        discount_code: nil
      )
    end

    it "stores the start of the current billing period from the subscription item for the usage dashboard" do
      handle(stripe_subscription_payload(type: "customer.subscription.created", user: user))

      expect(user.reload.subscription.current_period_start).to eq(Date.new(2026, 11, 15))
    end

    it "reads the renewal date from the subscription item, where Stripe's clover API version puts it" do
      handle(stripe_subscription_payload(
        type: "customer.subscription.created", user: user, current_period_end: Time.utc(2027, 2, 3)
      ))

      expect(user.reload.subscription.renewal_date).to eq(Date.new(2027, 2, 3))
    end

    it "asks Stripe for the discount behind the subscription's discount ids and stores the discounted price" do
      allow(stripe).to receive(:subscription_discount).with("sub_#{user.id}")
        .and_return(StripeClient::Discount.new(code: "STUDENT20", percent_off: 20))

      handle(stripe_subscription_payload(type: "customer.subscription.created", user: user, discount_ids: [ "di_123" ]))

      expect(user.reload.subscription).to have_attributes(price: BigDecimal("12.00"), discount_code: "STUDENT20")
    end

    it "looks up the discount before opening the database transaction" do
      transactions_before = ActiveRecord::Base.connection.open_transactions
      allow(stripe).to receive(:subscription_discount) do
        expect(ActiveRecord::Base.connection.open_transactions).to eq(transactions_before)
        StripeClient::Discount.new(code: "STUDENT20", percent_off: 20)
      end

      handle(stripe_subscription_payload(type: "customer.subscription.created", user: user, discount_ids: [ "di_123" ]))

      expect(stripe).to have_received(:subscription_discount)
    end

    it "does not call Stripe when the subscription has no discount" do
      expect(stripe).not_to receive(:subscription_discount)

      handle(stripe_subscription_payload(type: "customer.subscription.created", user: user))
    end
  end

  describe "customer.subscription.updated" do
    before { handle(stripe_subscription_payload(type: "customer.subscription.created", user: user)) }

    it "records a failed payment as past due and keeps the user on Pro" do
      handle(stripe_subscription_payload(type: "customer.subscription.updated", user: user, status: "past_due"))

      expect(user.reload.subscription.status).to eq("past_due")
      expect(user.subscription_tier).to eq("pro")
    end

    it "updates the renewal date and the cancel-at-period-end flag without adding a subscription" do
      expect {
        handle(stripe_subscription_payload(
          type: "customer.subscription.updated", user: user,
          current_period_end: Time.utc(2027, 1, 15), cancel_at_period_end: true
        ))
      }.not_to change(Subscription, :count)

      expect(user.reload.subscription).to have_attributes(renewal_date: Date.new(2027, 1, 15), cancel_at_period_end: true)
    end
  end

  describe "customer.subscription.deleted" do
    it "moves the user back to Free and marks the subscription canceled" do
      handle(stripe_subscription_payload(type: "customer.subscription.created", user: user))

      handle(stripe_subscription_payload(type: "customer.subscription.deleted", user: user, status: "canceled"))

      expect(user.reload.subscription_tier).to eq("free")
      expect(user.subscription.status).to eq("canceled")
    end
  end

  describe "a first payment that needs confirmation (3D Secure)" do
    def event(type, status:, created:)
      stripe_subscription_payload(type: "customer.subscription.#{type}", user: user, status: status, created: created)
    end

    before { handle(event(:created, status: "incomplete", created: 5.minutes.ago)) }

    it "keeps the subscription pending and the user on Free" do
      expect(user.reload.subscription.status).to eq("incomplete")
      expect(user.subscription_tier).to eq("free")
    end

    it "moves the user to Pro when Stripe reports the subscription active" do
      expect(handle(event(:updated, status: "active", created: 1.minute.ago))).to eq(:processed)

      expect(user.reload.subscription_tier).to eq("pro")
      expect(user.subscription.status).to eq("active")
    end

    it "treats incomplete_expired as final" do
      handle(event(:updated, status: "incomplete_expired", created: 2.minutes.ago))

      expect(handle(event(:updated, status: "active", created: 1.minute.ago))).to eq(:stale)
      expect(user.reload.subscription_tier).to eq("free")
      expect(user.subscription.status).to eq("canceled")
    end
  end

  describe "events that arrive out of order" do
    def event(type, created:, **options)
      stripe_subscription_payload(type: "customer.subscription.#{type}", user: user, created: created, **options)
    end

    before { handle(event(:created, created: 10.minutes.ago)) }

    it "skips an update that is older than the last event applied" do
      handle(event(:updated, created: 1.minute.ago, cancel_at_period_end: true))

      expect(handle(event(:updated, created: 5.minutes.ago, cancel_at_period_end: false))).to eq(:stale)
      expect(user.reload.subscription.cancel_at_period_end).to be(true)
    end

    it "does not bring Pro back when an older update arrives after the subscription was deleted" do
      handle(event(:deleted, created: 1.minute.ago, status: "canceled"))

      expect(handle(event(:updated, created: 5.minutes.ago, status: "active"))).to eq(:stale)
      expect(user.reload.subscription_tier).to eq("free")
      expect(user.subscription.status).to eq("canceled")
    end

    it "treats a deleted subscription as final, even for an update stamped in the same second" do
      now = Time.current
      handle(event(:deleted, created: now, status: "canceled"))

      expect(handle(event(:updated, created: now, status: "active"))).to eq(:stale)
      expect(user.reload.subscription_tier).to eq("free")
    end

    it "remembers when the last applied event was created" do
      created = Time.zone.at(2.minutes.ago.to_i)
      handle(event(:updated, created: created))

      expect(user.reload.subscription.stripe_event_created_at).to eq(created)
    end
  end

  describe "a second Stripe subscription for the same user" do
    def event(type, subscription_id:, **options)
      stripe_subscription_payload(type: "customer.subscription.#{type}", user: user,
                                  subscription_id: subscription_id, **options)
    end

    before do
      allow(Rails.error).to receive(:report)
      allow(stripe).to receive(:cancel_duplicate_subscription)
      handle(event(:created, subscription_id: "sub_first", created: 10.minutes.ago))
    end

    it "cancels and refunds the second subscription in Stripe, so the customer only pays once" do
      handle(event(:created, subscription_id: "sub_second"))

      expect(stripe).to have_received(:cancel_duplicate_subscription).with("sub_second")
      expect(stripe).not_to have_received(:cancel_duplicate_subscription).with("sub_first")
    end

    it "does not record the event when Stripe cannot cancel the duplicate, so Stripe retries it" do
      allow(stripe).to receive(:cancel_duplicate_subscription).and_raise(StripeClient::UnavailableError)

      expect { handle(event(:created, subscription_id: "sub_second", event_id: "evt_dup")) }
        .to raise_error(StripeClient::UnavailableError)
      expect(StripeWebhookEvent.exists?(stripe_event_id: "evt_dup")).to be(false)
    end

    it "does not cancel anything again when the canceled duplicate's own events arrive" do
      handle(event(:deleted, subscription_id: "sub_second", status: "canceled"))
      handle(event(:updated, subscription_id: "sub_second", status: "canceled"))

      expect(stripe).not_to have_received(:cancel_duplicate_subscription)
    end

    it "keeps the subscription the user already has and reports the second one" do
      expect(handle(event(:created, subscription_id: "sub_second"))).to eq(:ignored)

      expect(user.reload.subscription.stripe_subscription_id).to eq("sub_first")
      expect(Rails.error).to have_received(:report)
        .with(instance_of(described_class::DuplicateSubscriptionError), hash_including(handled: true))
    end

    it "does not move the user to Free when the second subscription is deleted" do
      handle(event(:deleted, subscription_id: "sub_second", status: "canceled"))

      expect(user.reload.subscription_tier).to eq("pro")
      expect(user.subscription).to have_attributes(stripe_subscription_id: "sub_first", status: "active")
    end

    it "replaces a canceled subscription when the user subscribes again" do
      handle(event(:deleted, subscription_id: "sub_first", status: "canceled", created: 5.minutes.ago))

      expect(handle(event(:created, subscription_id: "sub_again"))).to eq(:processed)
      expect(user.reload.subscription).to have_attributes(stripe_subscription_id: "sub_again", status: "active")
      expect(user.subscription_tier).to eq("pro")
    end
  end

  describe "repeated deliveries" do
    it "applies an event once and reports the second delivery as a duplicate" do
      payload = stripe_subscription_payload(type: "customer.subscription.created", user: user, event_id: "evt_retry")

      expect(handle(payload)).to eq(:processed)
      expect(handle(payload)).to eq(:duplicate)
      expect(Subscription.where(user: user).count).to eq(1)
      expect(StripeWebhookEvent.where(stripe_event_id: "evt_retry").count).to eq(1)
    end
  end

  describe "failures while applying an event" do
    it "rolls back the event record so Stripe's retry is processed" do
      payload = stripe_subscription_payload(type: "customer.subscription.created", user: user, event_id: "evt_fails")
      allow_any_instance_of(User).to receive(:update!).and_raise(ActiveRecord::RecordInvalid)

      expect { handle(payload) }.to raise_error(ActiveRecord::RecordInvalid)
      expect(StripeWebhookEvent.exists?(stripe_event_id: "evt_fails")).to be(false)
      expect(Subscription.where(user: user)).to be_empty
    end

    it "raises instead of saving a subscription without its billing period, so Stripe retries the event" do
      event = JSON.parse(stripe_subscription_payload(type: "customer.subscription.created", user: user,
                                                     event_id: "evt_no_period"))
      event["data"]["object"]["items"]["data"][0].except!("current_period_start", "current_period_end")
      event["data"]["object"]["current_period_end"] = Time.utc(2026, 12, 15).to_i # the pre-clover place

      expect { handle(event.to_json) }.to raise_error(described_class::MissingBillingPeriodError, /current_period/)
      expect(StripeWebhookEvent.exists?(stripe_event_id: "evt_no_period")).to be(false)
      expect(Subscription.where(user: user)).to be_empty
    end
  end

  describe "events for a user the app cannot find" do
    before { allow(Rails.error).to receive(:report) }

    it "ignores and reports an event whose user has been deleted, so Stripe stops retrying it" do
      deleted_user = User.new(id: 9_999)

      result = handle(stripe_subscription_payload(type: "customer.subscription.created", user: deleted_user))

      expect(result).to eq(:ignored)
      expect(Subscription.count).to eq(0)
      expect(Rails.error).to have_received(:report)
        .with(instance_of(described_class::UnknownUserError), hash_including(handled: true))
    end

    it "ignores and reports a subscription created in the Stripe dashboard without a user id" do
      payload = stripe_subscription_payload(type: "customer.subscription.created", user: user, metadata: {})

      expect(handle(payload)).to eq(:ignored)
      expect(user.reload.subscription_tier).to eq("free")
      expect(Rails.error).to have_received(:report).with(instance_of(described_class::UnknownUserError), anything)
    end

    it "falls back to the Stripe customer saved on the user when the event has no user id" do
      user.update!(stripe_customer_id: "cus_#{user.id}")

      expect(handle(stripe_subscription_payload(type: "customer.subscription.created", user: user, metadata: {})))
        .to eq(:processed)
      expect(user.reload.subscription_tier).to eq("pro")
    end

    it "records the event so a repeated delivery is skipped" do
      payload = stripe_subscription_payload(type: "customer.subscription.created", user: User.new(id: 9_999),
                                            event_id: "evt_orphan")
      handle(payload)

      expect(handle(payload)).to eq(:duplicate)
    end
  end

  describe "events the app does not use" do
    it "records them and changes nothing" do
      payload = { id: "evt_invoice", object: "event", type: "invoice.created", data: { object: {} } }.to_json

      expect(handle(payload)).to eq(:ignored)
      expect(user.reload.subscription_tier).to eq("free")
    end
  end
end
