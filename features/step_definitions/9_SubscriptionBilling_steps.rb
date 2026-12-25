# Step definitions for features/9_SubscriptionBilling.feature.
#
# Stripe API: the app looks up its Stripe wrapper through
# Rails.application.config.x.stripe_client (see docs/9_SubscriptionBilling.md),
# so these steps install FakeStripeClient instead of calling Stripe.
#
# Stripe webhooks: events are posted to /webhooks/stripe with a real
# "Stripe-Signature" header (t=<timestamp>,v1=<HMAC-SHA256>), signed with the
# test secret below, exactly as Stripe signs them.
#
# View contract: the current plan card has a data-current-plan attribute and
# each plan in the comparison table is wrapped in data-plan="free" / "pro".

STRIPE_TEST_WEBHOOK_SECRET = "whsec_cucumber_test_secret".freeze
PRO_PLAN_MONTHLY_CENTS = 1500

# Stands in for StripeClient. It records every request so steps can check
# what the app asked Stripe to do.
class FakeStripeClient
  CheckoutSession = Data.define(:id, :url, :user_id, :plan, :promotion_code)

  attr_accessor :checkout_outcome, :available, :already_subscribed
  attr_reader :checkout_sessions, :canceled_subscription_ids, :resumed_subscription_ids,
              :refunded_subscription_ids

  def initialize
    @checkout_outcome = :complete
    @available = true
    @promotion_codes = {}
    @checkout_sessions = []
    @canceled_subscription_ids = []
    @resumed_subscription_ids = []
    @refunded_subscription_ids = []
  end

  def accept_promotion_code(code, percent_off:)
    @promotion_codes[code] = percent_off
  end

  # The discount Stripe applied to a subscription, as StripeClient returns it
  # after expanding the subscription's discount ids.
  def apply_discount(stripe_subscription_id, code)
    @subscription_discounts ||= {}
    @subscription_discounts[stripe_subscription_id] = code
  end

  def subscription_discount(stripe_subscription_id)
    ensure_available!
    code = (@subscription_discounts || {})[stripe_subscription_id]
    StripeClient::Discount.new(code: code, percent_off: @promotion_codes.fetch(code)) if code
  end

  # Mirrors Stripe Checkout: Stripe sends the browser back to success_url
  # (with {CHECKOUT_SESSION_ID} filled in) or to cancel_url.
  def create_checkout_session(user:, plan:, success_url:, cancel_url:, promotion_code: nil, before_each_request: -> { })
    before_each_request.call
    ensure_available!
    raise StripeClient::AlreadySubscribedError, "Customer already has a subscription" if already_subscribed
    if promotion_code.present? && !@promotion_codes.key?(promotion_code)
      raise StripeClient::InvalidPromotionCodeError, "No such promotion code: '#{promotion_code}'"
    end

    id = "cs_test_#{@checkout_sessions.size + 1}"
    url = checkout_outcome == :complete ? success_url.sub("{CHECKOUT_SESSION_ID}", id) : cancel_url
    session = CheckoutSession.new(id: id, url: url, user_id: user.id, plan: plan.to_s, promotion_code: promotion_code.presence)
    @checkout_sessions << session
    session
  end

  def cancel_at_period_end(stripe_subscription_id)
    ensure_available!
    @canceled_subscription_ids << stripe_subscription_id
  end

  def resume(stripe_subscription_id)
    ensure_available!
    @resumed_subscription_ids << stripe_subscription_id
  end

  def cancel_duplicate_subscription(stripe_subscription_id)
    ensure_available!
    @refunded_subscription_ids << stripe_subscription_id
  end

  def billing_portal_url(user:, return_url:)
    ensure_available!
    return_url
  end

  private

  def ensure_available!
    raise StripeClient::UnavailableError, "Could not connect to Stripe" unless available
  end
end

def fake_stripe
  @fake_stripe ||= begin
    @original_stripe_client = Rails.application.config.x.stripe_client
    FakeStripeClient.new.tap { |client| Rails.application.config.x.stripe_client = client }
  end
end

# Events use the shape of Stripe API version 2026-02-25.clover, the version
# the installed stripe gem pins: the billing period is on the subscription
# item and discounts is a list of discount ids.
def stripe_subscription_event(type, user:, renews_on:, status: "active", discount_code: nil, event_id: nil,
                              created: Time.current, subscription_id: "sub_test_#{user.id}")
  period_end = Date.parse(renews_on)
  fake_stripe.apply_discount(subscription_id, discount_code) if discount_code

  {
    id: event_id || "evt_test_#{SecureRandom.hex(8)}",
    object: "event",
    api_version: "2026-02-25.clover",
    created: created.to_i,
    type: type,
    data: {
      object: {
        id: subscription_id,
        object: "subscription",
        customer: "cus_test_#{user.id}",
        status: status,
        cancel_at_period_end: false,
        metadata: { user_id: user.id.to_s },
        discounts: discount_code ? [ "di_test_#{user.id}" ] : [],
        items: {
          object: "list",
          data: [
            {
              id: "si_test_#{user.id}",
              object: "subscription_item",
              current_period_start: Time.utc(period_end.year, period_end.month, period_end.day).prev_month.to_i,
              current_period_end: Time.utc(period_end.year, period_end.month, period_end.day).to_i,
              discounts: [],
              price: { id: "price_pro_monthly", unit_amount: PRO_PLAN_MONTHLY_CENTS, currency: "usd", recurring: { interval: "month" } }
            }
          ]
        }
      }
    }
  }.to_json
end

def stripe_signature_header(payload, secret: STRIPE_TEST_WEBHOOK_SECRET)
  timestamp = Time.now.to_i
  signature = OpenSSL::HMAC.hexdigest("SHA256", secret, "#{timestamp}.#{payload}")
  "t=#{timestamp},v1=#{signature}"
end

def post_stripe_webhook(payload, signature: stripe_signature_header(payload))
  Rails.application.config.x.stripe_webhook_secret = STRIPE_TEST_WEBHOOK_SECRET
  page.driver.post(
    "/webhooks/stripe",
    payload,
    { "CONTENT_TYPE" => "application/json", "HTTP_STRIPE_SIGNATURE" => signature }
  )
end

def expect_stripe_webhook_accepted
  expect(page.driver.response.status).to eq(200)
end

After do
  Rails.application.config.x.stripe_client = @original_stripe_client if @fake_stripe
end

# ---------- Existing subscriptions ----------

Given("my Pro subscription renews on {string}") do |date|
  @subscription = Subscription.create!(
    user: @current_user,
    plan_tier: "pro",
    status: "active",
    stripe_customer_id: "cus_test_#{@current_user.id}",
    stripe_subscription_id: "sub_test_#{@current_user.id}",
    renewal_date: Date.parse(date),
    price: PRO_PLAN_MONTHLY_CENTS / 100.0,
    cancel_at_period_end: false
  )
end

Given("my last Pro payment failed") do
  @subscription.update!(status: "past_due")
end

Given("my Pro subscription is set to end at the end of the billing period") do
  @subscription.update!(cancel_at_period_end: true)
end

# ---------- Simulated Stripe API ----------

Given("Stripe is available") do
  fake_stripe.available = true
end

Given("Stripe is unavailable") do
  fake_stripe.available = false
end

Given("Stripe Checkout will complete the payment") do
  fake_stripe.checkout_outcome = :complete
end

Given("Stripe Checkout will be canceled by the user") do
  fake_stripe.checkout_outcome = :cancel
end

# Another tab holds the user's checkout lock while it creates its session.
Given("a checkout for me is already being set up in another tab") do
  @current_user.update_columns(checkout_locked_until: 10.seconds.from_now, checkout_lock_token: "other-tab")
end

# Stripe already has an active subscription for the user's customer, but its
# webhook has not reached the app, so the user still shows as Free.
Given("I already paid for Pro in another tab but Stripe has not confirmed it yet") do
  fake_stripe.already_subscribed = true
end

Given("Stripe accepts the discount code {string} for {int}% off") do |code, percent_off|
  fake_stripe.accept_promotion_code(code, percent_off: percent_off)
end

# ---------- Simulated Stripe webhooks ----------

# Stripe creates the subscription as incomplete when the card needs extra
# confirmation, such as 3D Secure.
When("Stripe reports my new Pro subscription is waiting for payment confirmation") do
  payload = stripe_subscription_event(
    "customer.subscription.created", user: @current_user, renews_on: "December 15, 2026",
                                     status: "incomplete", created: 1.minute.ago
  )
  post_stripe_webhook(payload)
  expect_stripe_webhook_accepted
end

When("Stripe confirms my Pro subscription renewing on {string}") do |date|
  post_stripe_webhook(stripe_subscription_event("customer.subscription.created", user: @current_user, renews_on: date))
  expect_stripe_webhook_accepted
end

When("Stripe confirms my Pro subscription renewing on {string} with the discount code {string}") do |date, code|
  payload = stripe_subscription_event(
    "customer.subscription.created", user: @current_user, renews_on: date, discount_code: code
  )
  post_stripe_webhook(payload)
  expect_stripe_webhook_accepted
end

When("Stripe reports that my subscription has ended") do
  payload = stripe_subscription_event(
    "customer.subscription.deleted",
    user: @current_user,
    renews_on: @subscription.renewal_date.strftime("%B %-d, %Y"),
    status: "canceled"
  )
  post_stripe_webhook(payload)
  expect_stripe_webhook_accepted
end

When("an older Stripe update saying my subscription is active arrives late") do
  payload = stripe_subscription_event(
    "customer.subscription.updated",
    user: @current_user,
    renews_on: @subscription.renewal_date.strftime("%B %-d, %Y"),
    created: 5.minutes.ago
  )
  post_stripe_webhook(payload)
  expect_stripe_webhook_accepted
end

When("Stripe reports a second Pro subscription for me") do
  fake_stripe
  payload = stripe_subscription_event(
    "customer.subscription.created", user: @current_user, renews_on: "December 15, 2026",
                                     subscription_id: "sub_test_second_#{@current_user.id}"
  )
  post_stripe_webhook(payload)
  expect_stripe_webhook_accepted
end

When("Stripe delivers the same Pro subscription confirmation twice") do
  payload = stripe_subscription_event(
    "customer.subscription.created",
    user: @current_user,
    renews_on: "December 15, 2026",
    event_id: "evt_test_retried_delivery"
  )

  2.times do
    post_stripe_webhook(payload)
    expect_stripe_webhook_accepted
  end
end

When("a forged Stripe webhook claims my Pro subscription was created") do
  payload = stripe_subscription_event("customer.subscription.created", user: @current_user, renews_on: "December 15, 2026")
  post_stripe_webhook(payload, signature: stripe_signature_header(payload, secret: "whsec_not_the_real_secret"))
end

# ---------- Requests outside the UI ----------

When("I update my account with the first name {string} and the subscription tier {string} in the same request") do |first_name, tier|
  page.driver.submit :patch, "/account", { user: { first_name: first_name, subscription_tier: tier } }
end

When("I send a checkout request for the Pro plan directly") do
  page.driver.submit :post, "/subscription/checkout", { plan: "pro" }
end

# ---------- Assertions ----------

Then("the current plan should include {int} call requests and {int} call minutes per month") do |calls, minutes|
  within("[data-current-plan]") do
    expect(page).to have_content("#{calls} call requests per month")
    expect(page).to have_content("#{minutes} call minutes per month")
  end
end

Then("the Pro plan should be offered at {string}") do |price|
  within("[data-plan='pro']") do
    expect(page).to have_content(price)
  end
end

Then("my subscription tier should be {string}") do |tier|
  expect(@current_user.reload.subscription_tier).to eq(tier)
end

Then("my first name should be {string}") do |first_name|
  expect(@current_user.reload.first_name).to eq(first_name)
end

Then("a Stripe Checkout session should have been created for the Pro plan") do
  expect(fake_stripe.checkout_sessions.size).to eq(1)

  session = fake_stripe.checkout_sessions.last
  expect(session.plan).to eq("pro")
  expect(session.user_id).to eq(@current_user.id)
end

Then("a Stripe Checkout session should have been created with the discount code {string}") do |code|
  expect(fake_stripe.checkout_sessions.size).to eq(1)
  expect(fake_stripe.checkout_sessions.last.promotion_code).to eq(code)
end

Then("no Stripe Checkout session should have been created") do
  expect(fake_stripe.checkout_sessions).to be_empty
end

Then("the webhook should be rejected with status {int}") do |status|
  expect(page.driver.response.status).to eq(status)
end

Then("Stripe should have been asked to cancel my subscription at the end of the billing period") do
  expect(fake_stripe.canceled_subscription_ids).to eq([ @subscription.stripe_subscription_id ])
  expect(@subscription.reload.cancel_at_period_end).to be(true)
end

Then("Stripe should have been asked to resume my subscription") do
  expect(fake_stripe.resumed_subscription_ids).to eq([ @subscription.stripe_subscription_id ])
  expect(@subscription.reload.cancel_at_period_end).to be(false)
end

Then("my Pro subscription should still be set to renew") do
  @subscription.reload
  expect(@subscription.status).to eq("active")
  expect(@subscription.cancel_at_period_end).to be(false)
end

Then("I should have exactly {int} subscription record(s)") do |count|
  expect(Subscription.where(user: @current_user).count).to eq(count)
end

Then("Stripe should have been asked to cancel and refund that second subscription") do
  expect(fake_stripe.refunded_subscription_ids).to eq([ "sub_test_second_#{@current_user.id}" ])
  expect(@current_user.reload.subscription.stripe_subscription_id).to eq(@subscription.stripe_subscription_id)
end
