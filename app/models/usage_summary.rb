# This billing period's usage for one user, compared with their plan's
# limits. Shared by the usage dashboard and the usage limiter.
class UsageSummary
  NEAR_LIMIT_PERCENT = 80

  Meter = Struct.new(:unit, :used, :limit) do
    # "call_requests", used as the meter's data-usage-meter key
    def key
      unit.parameterize(separator: "_")
    end

    def singular_unit
      unit.singularize
    end

    def remaining
      [ limit - used, 0 ].max
    end

    def percent_used
      [ used * 100 / limit, 100 ].min
    end

    def at_limit?
      used >= limit
    end

    def near_limit?
      !at_limit? && percent_used >= NEAR_LIMIT_PERCENT
    end
  end

  BreakdownRow = Struct.new(:business_name, :date, :minutes)

  attr_reader :user, :period

  def initialize(user, period: BillingPeriod.for(user))
    @user = user
    @period = period
  end

  def call_requests
    @call_requests ||= meter("call_request", "call requests", user.plan.monthly_call_requests)
  end

  def call_minutes
    @call_minutes ||= meter("call_minutes", "call minutes", user.plan.monthly_call_minutes)
  end

  def meters
    [ call_requests, call_minutes ]
  end

  def calls_placed?
    call_requests.used.positive?
  end

  # Reaching either limit blocks new call requests.
  def limit_reached_message
    full = meters.find(&:at_limit?)
    "You have reached your monthly limit of #{full.limit} #{full.unit}" if full
  end

  def breakdown
    records.metric("call_minutes")
           .joins(:call).includes(call: :business_contact)
           .order("calls.start_time")
           .map do |record|
             BreakdownRow.new(record.call.business_contact&.business_name, record.call.start_time.to_date, record.quantity)
           end
  end

  private

  def meter(metric, unit, limit)
    Meter.new(unit, records.metric(metric).sum(:quantity), limit)
  end

  def records
    user.usage_records.for_period(period.starts_on)
  end
end
