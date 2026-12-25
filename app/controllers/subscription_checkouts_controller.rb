# Sends Free users to Stripe Checkout to upgrade. Neither return page changes
# the user's tier: only a verified Stripe webhook does that.
class SubscriptionCheckoutsController < ApplicationController
  include StripeBilling

  before_action :require_login
  before_action :refuse_pro_users, only: :create

  def create
    session = Subscriptions::CheckoutLock.hold(current_user) do |lock|
      stripe_client.create_checkout_session(
        user: current_user,
        plan: "pro",
        promotion_code: promotion_code,
        success_url: checkout_success_url,
        cancel_url: cancel_subscription_checkout_url,
        before_each_request: -> { lock.renew! }
      )
    end
    redirect_to session.url, allow_other_host: true
  rescue Subscriptions::CheckoutLock::HeldError, Subscriptions::CheckoutLock::LostError
    redirect_to subscription_path,
                alert: "Your checkout is already being set up in another tab. Please try again in a moment."
  rescue StripeClient::AlreadySubscribedError
    redirect_to subscription_path, alert: "You already have a Pro subscription. It can take a minute to show up here."
  rescue StripeClient::InvalidPromotionCodeError
    redirect_to subscription_path, alert: "Discount code #{promotion_code} is invalid or expired"
  rescue StripeClient::UnavailableError
    redirect_to subscription_path, alert: "We could not reach Stripe. Please try again."
  end

  def success
  end

  def cancel
    redirect_to subscription_path, notice: "Upgrade canceled. You are still on the Free plan."
  end

  private

  def refuse_pro_users
    redirect_to subscription_path, alert: "You are already on the Pro plan" if current_user.pro?
  end

  def promotion_code
    params[:promotion_code].to_s.strip.presence
  end

  # Stripe replaces {CHECKOUT_SESSION_ID} itself, so the braces must not be
  # URL-encoded by the route helper.
  def checkout_success_url
    "#{success_subscription_checkout_url}?session_id={CHECKOUT_SESSION_ID}"
  end
end
