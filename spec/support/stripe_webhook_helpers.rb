# Builds Stripe subscription events and signs them the way Stripe does
# (Stripe-Signature: t=<timestamp>,v1=<HMAC-SHA256 of "timestamp.payload">).
#
# Events use the shape of API version 2026-02-25.clover, the version the
# installed stripe gem pins: the billing period is on each subscription item,
# and discounts is a list of discount ids that are not expanded.
module StripeWebhookHelpers
  WEBHOOK_SECRET = "whsec_rspec_test_secret".freeze

  def webhook_secret
    WEBHOOK_SECRET
  end

  def stripe_subscription_payload(type:, user:, event_id: "evt_#{SecureRandom.hex(6)}", created: Time.current,
                                  subscription_id: "sub_#{user.id}", metadata: { user_id: user.id.to_s },
                                  status: "active", current_period_start: Time.utc(2026, 11, 15),
                                  current_period_end: Time.utc(2026, 12, 15), unit_amount: 1500,
                                  discount_ids: [], cancel_at_period_end: false)
    {
      id: event_id,
      object: "event",
      api_version: "2026-02-25.clover",
      created: created.to_i,
      type: type,
      data: {
        object: {
          id: subscription_id,
          object: "subscription",
          customer: "cus_#{user.id}",
          status: status,
          cancel_at_period_end: cancel_at_period_end,
          metadata: metadata,
          discounts: discount_ids,
          items: {
            object: "list",
            data: [
              {
                id: "si_#{user.id}",
                object: "subscription_item",
                current_period_start: current_period_start.to_i,
                current_period_end: current_period_end.to_i,
                discounts: [],
                price: { id: "price_pro", object: "price", unit_amount: unit_amount }
              }
            ]
          }
        }
      }
    }.to_json
  end

  def stripe_signature(payload, secret: webhook_secret, timestamp: Time.now.to_i)
    "t=#{timestamp},v1=#{OpenSSL::HMAC.hexdigest('SHA256', secret, "#{timestamp}.#{payload}")}"
  end
end
