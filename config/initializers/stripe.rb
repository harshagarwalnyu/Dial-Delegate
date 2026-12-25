# Stripe runs in test mode (spec 2.3). Keys come from the environment so
# they never live in the repository.
Stripe.api_key = ENV["STRIPE_SECRET_KEY"]

# Stripe's defaults let one request take over seven minutes with retries.
# Subscriptions::CheckoutLock's lease is as long as one request can take, so
# these keep it near two minutes. Retries reuse an idempotency key, so a
# retried request never creates anything twice.
Stripe.open_timeout = 5
Stripe.write_timeout = 10
Stripe.read_timeout = 20
Stripe.max_network_retries = 2

Rails.application.config.x.stripe_webhook_secret = ENV["STRIPE_WEBHOOK_SECRET"]
