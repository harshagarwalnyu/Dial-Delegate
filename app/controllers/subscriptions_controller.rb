class SubscriptionsController < ApplicationController
  include StripeBilling

  STRIPE_DOWN_MESSAGE = "We could not reach Stripe. Your subscription was not changed.".freeze

  before_action :require_login
  before_action :require_subscription, only: %i[destroy resume billing_portal]

  def show
    @plan = current_user.plan
    @subscription = current_user.subscription if current_user.pro?
    @plans = Plan.all
  end

  # Cancels at the end of the billing period, so the user keeps what they paid for.
  def destroy
    set_cancel_at_period_end(true) { stripe_client.cancel_at_period_end(@subscription.stripe_subscription_id) }
  end

  def resume
    set_cancel_at_period_end(false) { stripe_client.resume(@subscription.stripe_subscription_id) }
  end

  def billing_portal
    redirect_to stripe_client.billing_portal_url(user: current_user, return_url: subscription_url),
                allow_other_host: true
  rescue StripeClient::UnavailableError
    redirect_to subscription_path, alert: "We could not reach Stripe. Please try again."
  end

  private

  def require_subscription
    @subscription = current_user.subscription if current_user.pro?
    redirect_to subscription_path, alert: "You do not have a Pro subscription" unless @subscription
  end

  # Asks Stripe first (the block) and only then records the change locally.
  def set_cancel_at_period_end(cancel)
    yield
    @subscription.update!(cancel_at_period_end: cancel)
    outcome = cancel ? "end" : "renew"
    redirect_to subscription_path,
                notice: "Your Pro plan will #{outcome} on #{helpers.long_date(@subscription.renewal_date)}"
  rescue StripeClient::UnavailableError
    redirect_to subscription_path, alert: STRIPE_DOWN_MESSAGE
  end
end
