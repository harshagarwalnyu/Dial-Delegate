module Subscriptions
  # Decides whether a user may create another call request this billing
  # period (spec 2.7). Reaching either monthly limit blocks new requests.
  class UsageLimiter
    def initialize(user)
      @summary = UsageSummary.new(user)
    end

    def allowed?
      message.nil?
    end

    def message
      @summary.limit_reached_message
    end
  end
end
