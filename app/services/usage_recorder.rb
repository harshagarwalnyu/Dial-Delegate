# Writes the append-only usage records that the dashboard and the usage
# limiter read (spec 2.8).
class UsageRecorder
  SECONDS_PER_MINUTE = 60.0

  class << self
    def record_call_request(call_request)
      record(call_request.user, metric: "call_request", quantity: 1)
    end

    # Telephony providers bill per started minute, so 61 seconds is 2 minutes.
    def record_call_minutes(call)
      minutes = (call.duration.to_i / SECONDS_PER_MINUTE).ceil
      record(call.call_request.user, metric: "call_minutes", quantity: minutes, call: call)
    end

    private

    def record(user, metric:, quantity:, call: nil)
      UsageRecord.create!(
        user: user,
        call: call,
        metric: metric,
        quantity: quantity,
        billing_period_start: BillingPeriod.for(user).starts_on
      )
    end
  end
end
