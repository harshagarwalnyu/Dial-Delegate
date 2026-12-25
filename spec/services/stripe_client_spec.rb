require "rails_helper"

RSpec.describe StripeClient do
  subject(:client) { described_class.new(price_ids: { "pro" => "price_pro_monthly" }) }

  let(:user) do
    User.create!(first_name: "Pat", last_name: "Lee", email: "pat@example.com", password: TEST_PASSWORD)
  end
  let(:checkout_session) { double("Stripe::Checkout::Session", id: "cs_test_1", url: "https://checkout.stripe.com/c/pay/cs_test_1") }

  def create_session(promotion_code: nil, before_each_request: -> { })
    client.create_checkout_session(
      user: user,
      plan: "pro",
      promotion_code: promotion_code,
      success_url: "https://app.test/subscription/checkout/success?session_id={CHECKOUT_SESSION_ID}",
      cancel_url: "https://app.test/subscription/checkout/cancel",
      before_each_request: before_each_request
    )
  end

  describe "#create_checkout_session" do
    let(:no_results) { double(data: []) }

    before do
      allow(Stripe::Customer).to receive(:create).and_return(double("Stripe::Customer", id: "cus_new"))
      allow(Stripe::Subscription).to receive(:list).and_return(no_results)
      allow(Stripe::Checkout::Session).to receive(:list).and_return(no_results)
    end

    it "starts a subscription checkout for the plan's Stripe price, tagged with the user id" do
      expect(Stripe::Checkout::Session).to receive(:create).with(
        hash_including(
          mode: "subscription",
          line_items: [ { price: "price_pro_monthly", quantity: 1 } ],
          client_reference_id: user.id.to_s,
          customer: "cus_new",
          subscription_data: { metadata: { user_id: user.id.to_s } },
          success_url: "https://app.test/subscription/checkout/success?session_id={CHECKOUT_SESSION_ID}",
          cancel_url: "https://app.test/subscription/checkout/cancel"
        )
      ).and_return(checkout_session)

      expect(create_session).to eq(checkout_session)
    end

    it "creates one Stripe customer for the user and saves it, so every checkout uses the same customer" do
      expect(Stripe::Customer).to receive(:create)
        .with({ email: "pat@example.com", metadata: { user_id: user.id.to_s } },
              { idempotency_key: "customer-for-user-#{user.id}" })
        .once.and_return(double("Stripe::Customer", id: "cus_new"))
      allow(Stripe::Checkout::Session).to receive(:create).and_return(checkout_session)

      2.times { create_session }

      expect(user.reload.stripe_customer_id).to eq("cus_new")
    end

    it "does not send the email instead of the customer" do
      expect(Stripe::Checkout::Session).to receive(:create)
        .with(hash_excluding(:customer_email)).and_return(checkout_session)

      create_session
    end

    it "reuses the Stripe customer saved on the user" do
      user.update!(stripe_customer_id: "cus_saved")
      expect(Stripe::Customer).not_to receive(:create)
      expect(Stripe::Checkout::Session).to receive(:create)
        .with(hash_including(customer: "cus_saved")).and_return(checkout_session)

      create_session
    end

    it "refuses to start a checkout when the customer already has an active subscription" do
      allow(Stripe::Subscription).to receive(:list)
        .with(customer: "cus_new", status: "all", limit: 10)
        .and_return(double(data: [ double(status: "canceled"), double(status: "active") ]))
      expect(Stripe::Checkout::Session).not_to receive(:create)

      expect { create_session }.to raise_error(StripeClient::AlreadySubscribedError)
    end

    it "refuses a second checkout while the first payment waits for confirmation (3D Secure)" do
      allow(Stripe::Subscription).to receive(:list).and_return(double(data: [ double(status: "incomplete") ]))
      expect(Stripe::Checkout::Session).not_to receive(:create)

      expect { create_session }.to raise_error(StripeClient::AlreadySubscribedError)
    end

    it "allows a new checkout when the customer's earlier subscriptions have ended" do
      allow(Stripe::Subscription).to receive(:list).and_return(double(data: [ double(status: "canceled") ]))
      expect(Stripe::Checkout::Session).to receive(:create).and_return(checkout_session)

      create_session
    end

    it "expires the customer's open checkout sessions, so a second tab cannot be paid" do
      allow(Stripe::Checkout::Session).to receive(:list)
        .with(customer: "cus_new", status: "open", limit: 10)
        .and_return(double(data: [ double(id: "cs_other_tab") ]))
      allow(Stripe::Checkout::Session).to receive(:create).and_return(checkout_session)
      expect(Stripe::Checkout::Session).to receive(:expire).with("cs_other_tab")

      create_session
    end

    it "applies an active promotion code as a discount" do
      allow(Stripe::PromotionCode).to receive(:list)
        .with(code: "STUDENT20", active: true, limit: 1)
        .and_return(double(data: [ double(id: "promo_123") ]))
      expect(Stripe::Checkout::Session).to receive(:create)
        .with(hash_including(discounts: [ { promotion_code: "promo_123" } ]))
        .and_return(checkout_session)

      create_session(promotion_code: "STUDENT20")
    end

    it "raises InvalidPromotionCodeError and creates no session for an unknown code" do
      allow(Stripe::PromotionCode).to receive(:list).and_return(double(data: []))
      expect(Stripe::Checkout::Session).not_to receive(:create)

      expect { create_session(promotion_code: "FAKECODE") }
        .to raise_error(StripeClient::InvalidPromotionCodeError, /FAKECODE/)
    end

    it "raises UnavailableError when Stripe cannot be reached" do
      allow(Stripe::Checkout::Session).to receive(:create)
        .and_raise(Stripe::APIConnectionError.new("Could not connect to Stripe"))

      expect { create_session }.to raise_error(StripeClient::UnavailableError)
    end

    it "runs before_each_request right before every Stripe request" do
      calls = []
      allow(Stripe::Customer).to receive(:create) { calls << :create_customer and double(id: "cus_new") }
      allow(Stripe::Subscription).to receive(:list) { calls << :list_subscriptions and no_results }
      allow(Stripe::PromotionCode).to receive(:list) { calls << :find_promotion_code and double(data: [ double(id: "promo_1") ]) }
      allow(Stripe::Checkout::Session).to receive(:list) { calls << :list_open_sessions and double(data: [ double(id: "cs_old") ]) }
      allow(Stripe::Checkout::Session).to receive(:expire) { calls << :expire_session }
      allow(Stripe::Checkout::Session).to receive(:create) { calls << :create_session and checkout_session }

      create_session(promotion_code: "STUDENT20", before_each_request: -> { calls << :check })

      expect(calls).to eq(%i[
        check create_customer check list_subscriptions check find_promotion_code
        check list_open_sessions check expire_session check create_session
      ])
    end

    it "makes no more Stripe requests once before_each_request raises" do
      allow(Stripe::Checkout::Session).to receive(:list).and_return(double(data: [ double(id: "cs_old") ]))
      checks = 0
      lost_lock = lambda do
        checks += 1
        raise Subscriptions::CheckoutLock::LostError if checks == 3
      end
      expect(Stripe::Checkout::Session).not_to receive(:expire)
      expect(Stripe::Checkout::Session).not_to receive(:create)

      expect { create_session(before_each_request: lost_lock) }.to raise_error(Subscriptions::CheckoutLock::LostError)
    end

    it "raises for a plan that has no Stripe price" do
      expect {
        client.create_checkout_session(user: user, plan: "free", success_url: "s", cancel_url: "c")
      }.to raise_error(KeyError, /free/)
    end
  end

  describe "#cancel_at_period_end" do
    it "asks Stripe to end the subscription when the billing period ends" do
      expect(Stripe::Subscription).to receive(:update).with("sub_123", cancel_at_period_end: true)

      client.cancel_at_period_end("sub_123")
    end

    it "raises UnavailableError when Stripe cannot be reached" do
      allow(Stripe::Subscription).to receive(:update).and_raise(Stripe::APIConnectionError.new("down"))

      expect { client.cancel_at_period_end("sub_123") }.to raise_error(StripeClient::UnavailableError)
    end
  end

  describe "#resume" do
    it "asks Stripe to keep renewing the subscription" do
      expect(Stripe::Subscription).to receive(:update).with("sub_123", cancel_at_period_end: false)

      client.resume("sub_123")
    end
  end

  describe "#subscription_discount" do
    def stripe_subscription(discounts)
      double("Stripe::Subscription", discounts: discounts)
    end

    def discount(code:, coupon_name: nil, percent_off: 20)
      promotion_code = code && double("Stripe::PromotionCode", code: code)
      coupon = double("Stripe::Coupon", id: "coupon_1", name: coupon_name, percent_off: percent_off)
      double("Stripe::Discount", promotion_code: promotion_code, source: double(coupon: coupon))
    end

    it "expands the subscription's discounts and returns the promotion code and percent off" do
      expect(Stripe::Subscription).to receive(:retrieve)
        .with(id: "sub_123", expand: [ "discounts.promotion_code", "discounts.source.coupon" ])
        .and_return(stripe_subscription([ discount(code: "STUDENT20") ]))

      expect(client.subscription_discount("sub_123"))
        .to eq(StripeClient::Discount.new(code: "STUDENT20", percent_off: 20))
    end

    it "falls back to the coupon's name for a discount added without a promotion code" do
      allow(Stripe::Subscription).to receive(:retrieve)
        .and_return(stripe_subscription([ discount(code: nil, coupon_name: "Launch offer", percent_off: 50) ]))

      expect(client.subscription_discount("sub_123").code).to eq("Launch offer")
    end

    it "returns nil when the subscription has no discount" do
      allow(Stripe::Subscription).to receive(:retrieve).and_return(stripe_subscription([]))

      expect(client.subscription_discount("sub_123")).to be_nil
    end

    it "raises UnavailableError when Stripe cannot be reached" do
      allow(Stripe::Subscription).to receive(:retrieve).and_raise(Stripe::APIConnectionError.new("down"))

      expect { client.subscription_discount("sub_123") }.to raise_error(StripeClient::UnavailableError)
    end
  end

  describe "#cancel_duplicate_subscription" do
    def paid_payment(id:, payment_intent: nil, charge: nil)
      double("Stripe::InvoicePayment", id: id, payment: double(payment_intent: payment_intent, charge: charge))
    end

    before do
      allow(Stripe::Subscription).to receive(:retrieve).with("sub_dup")
        .and_return(double(status: "active", latest_invoice: "in_dup"))
      allow(Stripe::Subscription).to receive(:cancel)
      allow(Stripe::InvoicePayment).to receive(:list).with(invoice: "in_dup", status: "paid")
        .and_return(double(data: [ paid_payment(id: "inpay_1", payment_intent: "pi_dup") ]))
      allow(Stripe::Refund).to receive(:create)
    end

    it "cancels the subscription right away and refunds what its invoice charged" do
      client.cancel_duplicate_subscription("sub_dup")

      expect(Stripe::Subscription).to have_received(:cancel).with("sub_dup")
      expect(Stripe::Refund).to have_received(:create)
        .with({ payment_intent: "pi_dup" }, { idempotency_key: "refund-duplicate-inpay_1" })
    end

    it "refunds a payment made without a payment intent through its charge" do
      allow(Stripe::InvoicePayment).to receive(:list)
        .and_return(double(data: [ paid_payment(id: "inpay_2", charge: "ch_dup") ]))

      client.cancel_duplicate_subscription("sub_dup")

      expect(Stripe::Refund).to have_received(:create)
        .with({ charge: "ch_dup" }, { idempotency_key: "refund-duplicate-inpay_2" })
    end

    it "only refunds when Stripe retries after the subscription was already canceled" do
      allow(Stripe::Subscription).to receive(:retrieve).and_return(double(status: "canceled", latest_invoice: "in_dup"))

      client.cancel_duplicate_subscription("sub_dup")

      expect(Stripe::Subscription).not_to have_received(:cancel)
      expect(Stripe::Refund).to have_received(:create)
    end

    it "treats a payment that was already refunded as done" do
      already_refunded = Stripe::InvalidRequestError.new("Charge has already been refunded", nil,
                                                         code: "charge_already_refunded")
      allow(Stripe::Refund).to receive(:create).and_raise(already_refunded)

      expect { client.cancel_duplicate_subscription("sub_dup") }.not_to raise_error
    end

    it "raises UnavailableError when Stripe cannot be reached" do
      allow(Stripe::Subscription).to receive(:retrieve).and_raise(Stripe::APIConnectionError.new("down"))

      expect { client.cancel_duplicate_subscription("sub_dup") }.to raise_error(StripeClient::UnavailableError)
    end
  end

  describe "#billing_portal_url" do
    it "returns the URL of a Stripe billing portal session for the user's Stripe customer" do
      Subscription.create!(user: user, plan_tier: "pro", status: "past_due", stripe_customer_id: "cus_123")
      expect(Stripe::BillingPortal::Session).to receive(:create)
        .with(customer: "cus_123", return_url: "https://app.test/subscription")
        .and_return(double(url: "https://billing.stripe.com/p/session/abc"))

      expect(client.billing_portal_url(user: user, return_url: "https://app.test/subscription"))
        .to eq("https://billing.stripe.com/p/session/abc")
    end
  end
end
