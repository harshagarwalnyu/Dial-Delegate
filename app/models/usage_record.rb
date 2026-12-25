# Append-only usage log (spec 2.8): one row per call request, and one row of
# call minutes per finished call. Read by the usage dashboard and the limiter.
class UsageRecord < ApplicationRecord
  METRICS = %w[call_request call_minutes].freeze

  belongs_to :user
  belongs_to :call, optional: true

  validates :metric, inclusion: { in: METRICS }
  validates :quantity, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :billing_period_start, presence: true

  scope :for_period, ->(starts_on) { where(billing_period_start: starts_on) }
  scope :metric, ->(name) { where(metric: name) }

  def readonly?
    persisted? || super
  end
end
