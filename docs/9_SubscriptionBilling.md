# Feature 9: Subscription & Billing Management

**Target user:** End User (Free and Pro tiers)
**Spec reference:** `docs/project_specification/feature_list.md` (Subscription & Billing Management), `core_requirements.md` sections 2.3 (Stripe) and 2.7 (Subscription Tiers & Feature Toggling)

Users see which plan they are on, compare it with the other plan, upgrade from Free to Pro through Stripe Checkout (optionally with a discount code), and cancel or resume their Pro plan. Stripe runs in test mode and is the source of truth for payments: a user's tier only changes when a signed Stripe webhook confirms it, never because the browser says a payment went through.

| Plan | Price | Call requests / month | Call minutes / month | Pro-only features |
|---|---|---|---|---|
| Free | $0.00 | 5 | 30 | None |
| Pro | $15.00 / month | 100 | 600 | Real-time transcription, automated follow-ups, calendar sync and integrations |

Prices and limits are read from `config/plans.yml`, so the numbers above are the defaults that the scenarios use.

## User Story 1: View my current plan

As a signed-in user
I want to see my current plan, what it includes, and when it renews
So that I can decide whether I need to upgrade, and know what I am paying for

**Acceptance criteria**
- **Happy path:** Given I am on the Free plan, when I open the subscription page, then I see "Current plan: Free", the Free limits (5 call requests and 30 call minutes per month), a comparison with the Pro plan at "$15.00 / month", and an "Upgrade to Pro" button.
- **Happy path:** Given I am on the Pro plan, when I open the subscription page, then I see "Current plan: Pro", the price, the status "Active", the renewal date (e.g. "Renews on December 15, 2026"), a "Cancel Subscription" button, and no "Upgrade to Pro" button.
- **Sad path:** Given I am not signed in, when I try to open the subscription page, then I am sent to the sign-in page with "Please sign in" (the same message feature 8 uses for every signed-in page).
- **Edge path:** Given Stripe reported that my last Pro payment failed (status `past_due`), when I open the subscription page, then I see "Your last payment failed" and an "Update Payment Method" button, and I still see "Current plan: Pro" because Stripe has not cancelled the subscription yet.

## User Story 2: Upgrade from Free to Pro

As a Free user
I want to upgrade to Pro through a secure checkout, using a discount code if I have one
So that I can unlock more calls and the premium features

**Acceptance criteria**
- **Happy path:** Given I am on the Free plan, when I press "Upgrade to Pro" and complete payment on Stripe Checkout, then I return to the app and see "Thanks! We are confirming your payment with Stripe.", and once Stripe's `customer.subscription.created` webhook arrives my tier is `pro` and the subscription page shows "Current plan: Pro".
- **Happy path:** Given I enter a valid discount code (e.g. "STUDENT20", 20% off) before upgrading, when Stripe confirms the subscription, then the subscription page shows the discounted price "$12.00 / month" and "Discount STUDENT20 applied".
- **Sad path:** Given I start the upgrade, when I cancel on the Stripe Checkout page, then I return to the subscription page, see "Upgrade canceled. You are still on the Free plan.", and my tier stays `free`.
- **Sad path:** Given I enter a discount code that Stripe does not recognise, when I press "Upgrade to Pro", then I see "Discount code FAKECODE is invalid or expired", no Checkout session is created, and I stay on the subscription page.
- **Edge path:** My tier can only change through a verified Stripe webhook: returning to the success page alone does not make me Pro, a webhook with a bad signature is rejected with `400 Bad Request`, an account update that changes my first name and also sets my own `subscription_tier` saves the name but ignores the tier, and a Pro user who sends a checkout request sees "You are already on the Pro plan" and no new Checkout session is created.

## User Story 3: Cancel or resume my Pro plan

As a Pro user
I want to cancel my Pro plan (and change my mind before it ends)
So that I stop paying for features I no longer need, without losing what I already paid for

**Acceptance criteria**
- **Happy path:** Given I am on the Pro plan, when I press "Cancel Subscription", then Stripe is asked to cancel at the end of the billing period, I see "Your Pro plan will end on December 15, 2026", I keep Pro until then, and a "Resume Pro" button appears.
- **Happy path:** Given my Pro plan is set to end, when I press "Resume Pro" before the end date, then Stripe is asked to keep the subscription and I see "Your Pro plan will renew on December 15, 2026".
- **Happy path:** Given my Pro plan has reached its end date, when Stripe sends `customer.subscription.deleted`, then my tier becomes `free`, the subscription page shows "Current plan: Free" with the "Upgrade to Pro" button again, and Pro-only pages such as integrations show their upgrade prompt (checked by feature 11's own scenarios).
- **Sad path:** Given Stripe cannot be reached, when I press "Cancel Subscription", then I see "We could not reach Stripe. Your subscription was not changed." and my subscription is still set to renew.
- **Edge path:** Given Stripe delivers the same webhook event twice (Stripe retries deliveries), when the second copy arrives, then it is ignored: I still have exactly one subscription record and my tier is unchanged.

**Out of scope:** Annual billing, more than two tiers, refunds and prorated credits, invoices and receipts inside the app (Stripe's hosted billing portal provides these), and admin changes to tier prices (feature 15, Tier & Feature Flag Configuration). Cancelling scheduled Pro-only follow-ups after a downgrade is done by a background job owned by feature 5 (Automated Follow-Ups); this feature only triggers it.

## MVC Components

- **Models:**
  - `Subscription` (new table from spec 2.4): `user_id:references`, `plan_tier:string` (`free`, `pro`), `stripe_customer_id:string`, `stripe_subscription_id:string` (unique), `status:string` (`active`, `past_due`, `canceled`), `renewal_date:date`, `price:decimal`, plus two new columns: `cancel_at_period_end:boolean` (default `false`) and `discount_code:string`. `belongs_to :user`; validates `plan_tier` and `status` inclusion. `User has_one :subscription` (current) and keeps `users.subscription_tier` in sync, as the spec requires.
  - `StripeWebhookEvent`: `stripe_event_id:string` (unique index), `event_type:string`, `processed_at:datetime`. The event id is saved in the same database transaction as the `Subscription` and `users.subscription_tier` update. If the update fails, the whole transaction rolls back, including the event id, so Stripe's retry is processed instead of skipped. Once an event has been committed, a repeat delivery is skipped.
  - `Plan` (plain Ruby object loaded from `config/plans.yml`): name, price, monthly call and minute limits, and the list of enabled features.
- **Services:**
  - `StripeClient`: a thin wrapper around the `stripe` gem with `create_checkout_session(user:, plan:, promotion_code:, success_url:, cancel_url:)`, `cancel_at_period_end(stripe_subscription_id)`, `resume(stripe_subscription_id)` and `billing_portal_url(user:, return_url:)`. It raises `StripeClient::InvalidPromotionCodeError` and `StripeClient::UnavailableError`. The app looks it up through `Rails.application.config.x.stripe_client`, so the Cucumber steps swap in a fake client and never call Stripe.
  - `Subscriptions::WebhookHandler`: verifies the `Stripe-Signature` header with `Rails.application.config.x.stripe_webhook_secret`, then records the event id and applies `customer.subscription.created/updated/deleted` to the `Subscription` row and `users.subscription_tier` in a single database transaction. On `deleted` it enqueues the follow-up cancellation job.
- **Views:**
  - `subscriptions/show.html.erb`: the current plan card ("Current plan: Free/Pro", price, status, renewal or end date, discount), the Free vs Pro comparison table, a "Discount code" field with "Upgrade to Pro" for Free users, "Cancel Subscription" or "Resume Pro" for Pro users, and a past-due banner with "Update Payment Method".
  - `subscription_checkouts/success.html.erb`: the "We are confirming your payment with Stripe" page shown after Checkout.
- **Controllers:**
  - `SubscriptionsController#show` (`GET /subscription`) and `#destroy` (`DELETE /subscription`, cancel at period end), plus `#resume` (`POST /subscription/resume`). All require sign-in.
  - `SubscriptionCheckoutsController#create` (`POST /subscription/checkout`) creates the Checkout session and redirects to Stripe; it refuses if the user is already Pro. `#success` and `#cancel` are the pages Stripe returns to. Neither of them changes the user's tier.
  - `Webhooks::StripeController#create` (`POST /webhooks/stripe`) skips CSRF and authentication, returns `400` for a missing or invalid signature, `500` if applying the event fails (the transaction is rolled back, so Stripe retries the delivery), and `200` otherwise (including for duplicate events).
  - `Api::V1::SubscriptionsController` (`GET/POST/PATCH /api/v1/subscription`) exposes the same actions to the React client, with Pundit making sure users only see their own subscription.
  - `AccountsController#update` (feature 8) must not permit `subscription_tier`, so users cannot upgrade themselves.

## Implementation notes

- Routes: `GET /subscription`, `DELETE /subscription`, `POST /subscription/resume`, `POST /subscription/billing_portal`, `POST /subscription/checkout`, `GET /subscription/checkout/success`, `GET /subscription/checkout/cancel`, and `POST /webhooks/stripe`.
- Configuration: `STRIPE_SECRET_KEY`, `STRIPE_WEBHOOK_SECRET` and `STRIPE_PRO_PRICE_ID` are read from the environment (`config/initializers/stripe.rb`, `StripeClient`).
- `Webhooks::StripeController` inherits from `ActionController::API`, so Stripe's requests skip the session, CSRF and browser-version checks; the `Stripe-Signature` header is verified with `Stripe::Webhook.construct_event`, which also rejects events signed more than five minutes ago.
- Users who cancel keep their `Subscription` row (status `canceled`), so upgrading again updates the same row.
- Webhook payloads follow Stripe API version `2026-02-25.clover`, which the `stripe` gem pins: the renewal date is read from the subscription item (`items.data[0].current_period_end`), and the discount code and percent off are looked up with `StripeClient#subscription_discount`, because events only list discount ids.
- A subscription whose first payment waits for confirmation (Stripe status `incomplete`, e.g. 3D Secure) is stored as `incomplete`: the user stays Free, but a later `active` event still applies. Only `canceled` and `incomplete_expired` are final, and checkout treats an `incomplete` subscription as already billing.
- Stripe does not deliver events in order. `subscriptions.stripe_event_created_at` stores the creation time of the last applied event; older events for the same subscription, and any event after Stripe deleted it, are skipped.
- Each user has one Stripe customer (`users.stripe_customer_id`). Checkout refuses to start while that customer has an active subscription and expires the customer's other open checkout sessions. Checkout is also serialized per user by `Subscriptions::CheckoutLock` (`users.checkout_locked_until`, claimed with one conditional `UPDATE`), so two simultaneous requests cannot both pass those checks. The lock is a lease with a per-request token (`users.checkout_lock_token`): only the request that holds it can renew or release it, so a request that outlives its lease never clears a lock another request took over. The lease is renewed before every Stripe request of the checkout, and a request whose lock was taken over stops before its next Stripe call. The lease lasts longer than one Stripe request can take with the timeouts set in `config/initializers/stripe.rb`, so it cannot run out while a request is waiting on Stripe. If a second subscription still reaches the webhook, it does not replace the active one: `StripeClient#cancel_duplicate_subscription` cancels it in Stripe and refunds its paid invoice before the event is recorded, and it is reported.
- An event whose user cannot be found (deleted, or a subscription made in the Stripe dashboard without `metadata.user_id` for a customer the app does not know) is reported with `Rails.error.report` and answered with 200, so Stripe stops retrying it.
- Not built in this increment: `Api::V1::SubscriptionsController` for the React client, and enqueuing feature 5's follow-up cancellation job on `customer.subscription.deleted`.
