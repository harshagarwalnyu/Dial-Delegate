# The dates a user's usage is counted over (feature 10). Free users are billed
# by calendar month. Pro users take both boundaries from their Stripe
# subscription, so month-end periods (e.g. Jan 31 to Feb 27) stay exact.
class BillingPeriod
  attr_reader :starts_on, :resets_on

  def self.for(user, today: Date.current)
    subscription = user.subscription if user.pro?
    if subscription&.current_period_start && subscription.renewal_date
      new(starts_on: subscription.current_period_start, resets_on: subscription.renewal_date)
    else
      new(starts_on: today.beginning_of_month, resets_on: today.next_month.beginning_of_month)
    end
  end

  def initialize(starts_on:, resets_on:)
    @starts_on = starts_on
    @resets_on = resets_on
  end

  def ends_on
    resets_on - 1
  end

  def include?(date)
    (starts_on..ends_on).cover?(date)
  end
end
