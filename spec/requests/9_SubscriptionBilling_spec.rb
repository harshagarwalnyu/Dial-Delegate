require "rails_helper"
require "support/stripe_webhook_helpers"

RSpec.describe "Subscription & Billing Management", type: :request do
  include StripeWebhookHelpers

  let(:user) do
    User.create!(
      first_name: "Pat", last_name: "Lee", email: "pat@example.com",
      password: TEST_PASSWORD, subscription_tier: "free"
    )
  end

  let(:stripe) { instance_double(StripeClient) }
  let(:checkout_session) { double("Stripe::Checkout::Session", id: "cs_test_1", url: "https://checkout.stripe.com/c/pay/cs_test_1") }

  before { Rails.application.config.x.stripe_client = stripe }
  after { Rails.application.config.x.stripe_client = nil }

  def sign_in(account)
    post session_path, params: { email: account.email, password: TEST_PASSWORD }
  end

  def make_pro(account, **attributes)
    account.update!(subscription_tier: "pro")
    Subscription.create!(
      user: account,
      plan_tier: "pro",
      status: "active",
      stripe_customer_id: "cus_#{account.id}",
      stripe_subscription_id: "sub_#{account.id}",
      renewal_date: Date.new(2026, 12, 15),
      price: 15.00,
      **attributes
    )
  end

  describe "GET /subscription" do
    context "when signed out" do
      it "redirects to the sign-in page" do
        get subscription_path

        expect(response).to redirect_to(new_session_path)
        expect(flash[:alert]).to eq("Please sign in")
      end
    end

    context "when signed in on the free tier" do
      before do
        sign_in(user)
        get subscription_path
      end

      it "shows the Free plan with its monthly limits" do
        expect(response).to have_http_status(:ok)
        expect(response.body).to include("Current plan: Free")
        expect(response.body).to include("5 call requests per month")
        expect(response.body).to include("30 call minutes per month")
      end

      it "compares it with the Pro plan and its price" do
        expect(response.body).to include("$15.00 / month")
        expect(response.body).to include("100 call requests per month")
      end

      it "offers an upgrade with an optional discount code" do
        expect(response.body).to include("Upgrade to Pro")
        expect(response.body).to include("Discount code")
        expect(response.body).not_to include("Cancel Subscription")
      end
    end

    context "when signed in on the pro tier" do
      it "shows the price, status and renewal date with a cancel button" do
        make_pro(user)
        sign_in(user)

        get subscription_path

        expect(response.body).to include("Current plan: Pro")
        expect(response.body).to include("$15.00 / month")
        expect(response.body).to include("Active")
        expect(response.body).to include("Renews on December 15, 2026")
        expect(response.body).to include("Cancel Subscription")
        expect(response.body).not_to include("Upgrade to Pro")
      end

      it "shows the discounted price and the discount code that was applied" do
        make_pro(user, price: 12.00, discount_code: "STUDENT20")
        sign_in(user)

        get subscription_path

        expect(response.body).to include("$12.00 / month")
        expect(response.body).to include("Discount STUDENT20 applied")
      end

      it "shows the end date and a resume button when the plan is set to end" do
        make_pro(user, cancel_at_period_end: true)
        sign_in(user)

        get subscription_path

        expect(response.body).to include("Ends on December 15, 2026")
        expect(response.body).to include("Resume Pro")
        expect(response.body).not_to include("Cancel Subscription")
      end

      it "warns about a failed payment and offers to update the card while keeping Pro" do
        make_pro(user, status: "past_due")
        sign_in(user)

        get subscription_path

        expect(response.body).to include("Your last payment failed")
        expect(response.body).to include("Update Payment Method")
        expect(response.body).to include("Current plan: Pro")
      end
    end
  end

  describe "POST /subscription/checkout" do
    context "when signed out" do
      it "redirects to the sign-in page without contacting Stripe" do
        expect(stripe).not_to receive(:create_checkout_session)

        post subscription_checkout_path

        expect(response).to redirect_to(new_session_path)
      end
    end

    context "when signed in on the free tier" do
      before { sign_in(user) }

      it "creates a Pro checkout session for the user and sends them to Stripe" do
        expect(stripe).to receive(:create_checkout_session).with(
          user: user,
          plan: "pro",
          promotion_code: nil,
          success_url: "http://www.example.com/subscription/checkout/success?session_id={CHECKOUT_SESSION_ID}",
          cancel_url: "http://www.example.com/subscription/checkout/cancel",
          before_each_request: an_instance_of(Proc)
        ).and_return(checkout_session)

        post subscription_checkout_path

        expect(response).to redirect_to("https://checkout.stripe.com/c/pay/cs_test_1")
      end

      it "passes a discount code to Stripe without surrounding spaces" do
        expect(stripe).to receive(:create_checkout_session)
          .with(hash_including(promotion_code: "STUDENT20"))
          .and_return(checkout_session)

        post subscription_checkout_path, params: { promotion_code: "  STUDENT20 " }
      end

      it "stays on the subscription page when Stripe rejects the discount code" do
        allow(stripe).to receive(:create_checkout_session)
          .and_raise(StripeClient::InvalidPromotionCodeError, "No such promotion code: 'FAKECODE'")

        post subscription_checkout_path, params: { promotion_code: "FAKECODE" }

        expect(response).to redirect_to(subscription_path)
        expect(flash[:alert]).to eq("Discount code FAKECODE is invalid or expired")
        expect(user.reload.subscription_tier).to eq("free")
      end

      it "refuses a checkout while another one for the same user is still being set up" do
        user.update_columns(checkout_locked_until: 10.seconds.from_now, checkout_lock_token: "other-tab")
        expect(stripe).not_to receive(:create_checkout_session)

        post subscription_checkout_path

        expect(response).to redirect_to(subscription_path)
        expect(flash[:alert]).to eq("Your checkout is already being set up in another tab. Please try again in a moment.")
      end

      it "releases the checkout lock once the session is created" do
        allow(stripe).to receive(:create_checkout_session).and_return(checkout_session)

        post subscription_checkout_path

        expect(user.reload).to have_attributes(checkout_locked_until: nil, checkout_lock_token: nil)
      end

      it "stops a checkout whose lock another request took over before its next Stripe call" do
        allow(stripe).to receive(:create_checkout_session) do |before_each_request:, **|
          before_each_request.call
          user.update_columns(checkout_locked_until: 2.minutes.from_now, checkout_lock_token: "other-tab")
          before_each_request.call
          checkout_session
        end

        post subscription_checkout_path

        expect(response).to redirect_to(subscription_path)
        expect(flash[:alert]).to eq("Your checkout is already being set up in another tab. Please try again in a moment.")
        expect(user.reload.checkout_lock_token).to eq("other-tab")
      end

      it "refuses a second checkout when Stripe already has an active subscription for the user" do
        allow(stripe).to receive(:create_checkout_session).and_raise(StripeClient::AlreadySubscribedError)

        post subscription_checkout_path

        expect(response).to redirect_to(subscription_path)
        expect(flash[:alert]).to eq("You already have a Pro subscription. It can take a minute to show up here.")
      end

      it "stays on the subscription page when Stripe cannot be reached" do
        allow(stripe).to receive(:create_checkout_session).and_raise(StripeClient::UnavailableError)

        post subscription_checkout_path

        expect(response).to redirect_to(subscription_path)
        expect(flash[:alert]).to eq("We could not reach Stripe. Please try again.")
      end
    end

    context "when signed in on the pro tier" do
      it "refuses to start a second checkout" do
        make_pro(user)
        sign_in(user)
        expect(stripe).not_to receive(:create_checkout_session)

        post subscription_checkout_path

        expect(response).to redirect_to(subscription_path)
        expect(flash[:alert]).to eq("You are already on the Pro plan")
      end
    end
  end

  describe "GET /subscription/checkout/success" do
    it "tells the user Stripe is confirming the payment without upgrading them" do
      sign_in(user)

      get success_subscription_checkout_path(session_id: "cs_test_1")

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Thanks! We are confirming your payment with Stripe.")
      expect(user.reload.subscription_tier).to eq("free")
    end
  end

  describe "GET /subscription/checkout/cancel" do
    it "returns to the subscription page and keeps the free tier" do
      sign_in(user)

      get cancel_subscription_checkout_path

      expect(response).to redirect_to(subscription_path)
      expect(flash[:notice]).to eq("Upgrade canceled. You are still on the Free plan.")
      expect(user.reload.subscription_tier).to eq("free")
    end
  end

  describe "POST /webhooks/stripe" do
    let(:payload) { stripe_subscription_payload(type: "customer.subscription.created", user: user) }

    before { Rails.application.config.x.stripe_webhook_secret = webhook_secret }
    after { Rails.application.config.x.stripe_webhook_secret = nil }

    def deliver(body, signature: stripe_signature(body))
      post stripe_webhook_path, params: body,
           headers: { "CONTENT_TYPE" => "application/json", "Stripe-Signature" => signature }
    end

    it "applies a correctly signed event without a signed-in user or CSRF token" do
      deliver(payload)

      expect(response).to have_http_status(:ok)
      expect(user.reload.subscription_tier).to eq("pro")
    end

    it "answers 200 to a repeated delivery without applying it again" do
      2.times { deliver(payload) }

      expect(response).to have_http_status(:ok)
      expect(Subscription.where(user: user).count).to eq(1)
    end

    it "rejects a forged event with 400 and leaves the tier alone" do
      deliver(payload, signature: stripe_signature(payload, secret: "whsec_forged"))

      expect(response).to have_http_status(:bad_request)
      expect(user.reload.subscription_tier).to eq("free")
    end

    it "answers 500 when the event cannot be applied, so Stripe retries it" do
      allow_any_instance_of(Subscription).to receive(:update!).and_raise(ActiveRecord::RecordInvalid)

      deliver(payload)

      expect(response).to have_http_status(:internal_server_error)
      expect(user.reload.subscription_tier).to eq("free")
    end

    it "answers 200 to an event for a user the app cannot find, so Stripe stops retrying it" do
      deliver(stripe_subscription_payload(type: "customer.subscription.created", user: User.new(id: 9_999)))

      expect(response).to have_http_status(:ok)
    end
  end

  describe "DELETE /subscription" do
    let!(:subscription) { make_pro(user) }

    before { sign_in(user) }

    it "asks Stripe to cancel at the end of the period and keeps Pro until then" do
      expect(stripe).to receive(:cancel_at_period_end).with("sub_#{user.id}")

      delete subscription_path

      expect(response).to redirect_to(subscription_path)
      expect(flash[:notice]).to eq("Your Pro plan will end on December 15, 2026")
      expect(subscription.reload.cancel_at_period_end).to be(true)
      expect(user.reload.subscription_tier).to eq("pro")
    end

    it "changes nothing when Stripe cannot be reached" do
      allow(stripe).to receive(:cancel_at_period_end).and_raise(StripeClient::UnavailableError)

      delete subscription_path

      expect(flash[:alert]).to eq("We could not reach Stripe. Your subscription was not changed.")
      expect(subscription.reload.cancel_at_period_end).to be(false)
    end

    it "does nothing for a free user who has no subscription" do
      user.update!(subscription_tier: "free")
      expect(stripe).not_to receive(:cancel_at_period_end)

      delete subscription_path

      expect(response).to redirect_to(subscription_path)
      expect(flash[:alert]).to eq("You do not have a Pro subscription")
    end
  end

  describe "POST /subscription/resume" do
    let!(:subscription) { make_pro(user, cancel_at_period_end: true) }

    before { sign_in(user) }

    it "asks Stripe to keep the subscription and shows the renewal date" do
      expect(stripe).to receive(:resume).with("sub_#{user.id}")

      post resume_subscription_path

      expect(response).to redirect_to(subscription_path)
      expect(flash[:notice]).to eq("Your Pro plan will renew on December 15, 2026")
      expect(subscription.reload.cancel_at_period_end).to be(false)
    end

    it "keeps the plan set to end when Stripe cannot be reached" do
      allow(stripe).to receive(:resume).and_raise(StripeClient::UnavailableError)

      post resume_subscription_path

      expect(flash[:alert]).to eq("We could not reach Stripe. Your subscription was not changed.")
      expect(subscription.reload.cancel_at_period_end).to be(true)
    end
  end

  describe "POST /subscription/billing_portal" do
    it "sends a Pro user to Stripe's billing portal to update their card" do
      make_pro(user, status: "past_due")
      sign_in(user)
      allow(stripe).to receive(:billing_portal_url)
        .with(user: user, return_url: "http://www.example.com/subscription")
        .and_return("https://billing.stripe.com/p/session/abc")

      post billing_portal_subscription_path

      expect(response).to redirect_to("https://billing.stripe.com/p/session/abc")
    end

    it "requires sign-in" do
      post billing_portal_subscription_path

      expect(response).to redirect_to(new_session_path)
    end
  end
end
