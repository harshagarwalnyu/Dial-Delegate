# One row per Stripe webhook event the app has applied, so a retried
# delivery of the same event is skipped (spec 2.3).
class StripeWebhookEvent < ApplicationRecord
  validates :stripe_event_id, presence: true, uniqueness: true
  validates :event_type, presence: true
end
