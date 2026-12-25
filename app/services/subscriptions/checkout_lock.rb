module Subscriptions
  # Lets one checkout per user be set up at a time, so two simultaneous
  # requests cannot both pass StripeClient's checks and create two sessions.
  # The lock is claimed with one conditional UPDATE, so only one request can
  # get it, and no database transaction stays open while Stripe is called.
  #
  # The lock is a lease that runs out on its own, so a request that dies does
  # not lock the user out. Each hold has its own token, and only the holder
  # whose token is still on the row can renew or release it:
  #
  # - release never clears a lock that another request took over after this
  #   one's lease ran out.
  # - renew! is called before every Stripe request of the checkout. It extends
  #   the lease, or raises LostError once another request has taken it over,
  #   so a request that outlived its lease stops before its next Stripe call.
  # - The lease lasts longer than one Stripe request can take, retries
  #   included, so it cannot run out while a request is waiting on Stripe.
  class CheckoutLock
    class HeldError < StandardError; end
    class LostError < StandardError; end

    # Spare time for the database work between two Stripe requests.
    MARGIN = 10.seconds

    def self.hold(user, &block)
      new(user).hold(&block)
    end

    # The longest one Stripe request can take: every try can wait out each
    # timeout, and Stripe waits at most max_network_retry_delay between tries.
    def self.duration
      per_try = Stripe.open_timeout + Stripe.write_timeout + Stripe.read_timeout
      retries = Stripe.max_network_retries
      ((retries + 1) * per_try + retries * Stripe.max_network_retry_delay).seconds + MARGIN
    end

    def initialize(user)
      @user = user
      @token = SecureRandom.uuid
    end

    def hold
      claim
      begin
        yield self
      ensure
        release
      end
    end

    # Still allowed after the lease ran out if no other request claimed it,
    # because claiming always replaces the token.
    def renew!
      renewed = owned.update_all(checkout_locked_until: self.class.duration.from_now)
      raise LostError, "Another request took over the checkout lock for user #{@user.id}" unless renewed == 1
    end

    private

    def claim
      claimed = User.where(id: @user.id)
                    .where("checkout_locked_until IS NULL OR checkout_locked_until < ?", Time.current)
                    .update_all(checkout_locked_until: self.class.duration.from_now, checkout_lock_token: @token)
      raise HeldError, "A checkout for user #{@user.id} is already being set up" unless claimed == 1
    end

    def release
      owned.update_all(checkout_locked_until: nil, checkout_lock_token: nil)
    end

    def owned
      User.where(id: @user.id, checkout_lock_token: @token)
    end
  end
end
