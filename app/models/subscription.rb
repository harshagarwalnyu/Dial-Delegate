# A user's paid Stripe subscription (spec 2.4). Stripe is the source of truth:
# rows are written by Subscriptions::WebhookHandler, never by the user.
class Subscription < ApplicationRecord
  # incomplete: Stripe is waiting for the first payment to be confirmed (for
  # example 3D Secure). The user stays Free until it becomes active.
  STATUSES = %w[active past_due incomplete canceled].freeze
  PRO_STATUSES = %w[active past_due].freeze

  belongs_to :user

  validates :plan_tier, inclusion: { in: ->(_) { Plan.tiers } }
  validates :status, inclusion: { in: STATUSES }
  validates :stripe_subscription_id, uniqueness: true, allow_nil: true

  def plan
    Plan.find(plan_tier)
  end

  def past_due?
    status == "past_due"
  end

  def canceled?
    status == "canceled"
  end

  def grants_pro?
    PRO_STATUSES.include?(status)
  end
end
