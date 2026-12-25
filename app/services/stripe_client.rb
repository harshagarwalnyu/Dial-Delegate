# Thin wrapper around the Stripe API used by the subscription pages.
# Controllers look it up through Rails.application.config.x.stripe_client,
# so tests can swap in a fake client and never call Stripe.
class StripeClient
  class Error < StandardError; end
  class InvalidPromotionCodeError < Error; end
  class UnavailableError < Error; end
  class AlreadySubscribedError < Error; end

  # Stripe statuses of a subscription that is billing the customer, or whose
  # first payment is still waiting for confirmation (incomplete).
  BILLING_STATUSES = %w[active trialing past_due unpaid incomplete].freeze

  Discount = Data.define(:code, :percent_off)

  def initialize(price_ids: { "pro" => ENV["STRIPE_PRO_PRICE_ID"] })
    @price_ids = price_ids
  end

  # Calls before_each_request right before every Stripe request, so the
  # caller can stop the checkout as soon as it no longer holds its checkout
  # lock (Subscriptions::CheckoutLock#renew!).
  def create_checkout_session(user:, plan:, success_url:, cancel_url:, promotion_code: nil, before_each_request: -> { })
    price = @price_ids.fetch(plan.to_s)
    check = before_each_request

    rescue_connection_errors do
      customer = customer_id_for(user, check)
      raise AlreadySubscribedError, "Stripe customer #{customer} already has a subscription" if billing?(customer, check)

      params = {
        mode: "subscription",
        line_items: [ { price: price, quantity: 1 } ],
        client_reference_id: user.id.to_s,
        customer: customer,
        subscription_data: { metadata: { user_id: user.id.to_s } },
        success_url: success_url,
        cancel_url: cancel_url
      }
      if promotion_code.present?
        params[:discounts] = [ { promotion_code: promotion_code_id(promotion_code, check) } ]
      end

      expire_open_checkout_sessions(customer, check)
      check.call
      Stripe::Checkout::Session.create(params)
    end
  end

  def cancel_at_period_end(stripe_subscription_id)
    rescue_connection_errors do
      Stripe::Subscription.update(stripe_subscription_id, cancel_at_period_end: true)
    end
  end

  def resume(stripe_subscription_id)
    rescue_connection_errors do
      Stripe::Subscription.update(stripe_subscription_id, cancel_at_period_end: false)
    end
  end

  def subscription_discount(stripe_subscription_id)
    rescue_connection_errors do
      subscription = Stripe::Subscription.retrieve(
        id: stripe_subscription_id, expand: [ "discounts.promotion_code", "discounts.source.coupon" ]
      )
      discount = subscription.discounts.first
      next unless discount

      coupon = discount.source.coupon
      Discount.new(code: discount.promotion_code&.code || coupon.name || coupon.id, percent_off: coupon.percent_off)
    end
  end

  # Cancels a subscription that duplicates the one the user already has (two
  # checkouts that raced) and refunds what it charged, so the customer only
  # pays once. Safe to repeat when Stripe retries the webhook.
  def cancel_duplicate_subscription(stripe_subscription_id)
    rescue_connection_errors do
      subscription = Stripe::Subscription.retrieve(stripe_subscription_id)
      Stripe::Subscription.cancel(stripe_subscription_id) unless subscription.status == "canceled"
      refund_invoice(subscription.latest_invoice) if subscription.latest_invoice
    end
  end

  def billing_portal_url(user:, return_url:)
    rescue_connection_errors do
      Stripe::BillingPortal::Session.create(
        customer: user.subscription.stripe_customer_id,
        return_url: return_url
      ).url
    end
  end

  private

  # The idempotency key makes Stripe return the same customer when two
  # requests for the same user race to create one.
  def customer_id_for(user, check)
    return user.stripe_customer_id if user.stripe_customer_id.present?

    check.call
    customer = Stripe::Customer.create(
      { email: user.email, metadata: { user_id: user.id.to_s } },
      { idempotency_key: "customer-for-user-#{user.id}" }
    )
    user.update!(stripe_customer_id: customer.id)
    customer.id
  end

  # Checks Stripe rather than the local row, which only changes when the
  # webhook arrives.
  def billing?(customer, check)
    check.call
    Stripe::Subscription.list(customer: customer, status: "all", limit: 10).data
                        .any? { |subscription| BILLING_STATUSES.include?(subscription.status) }
  end

  # A checkout left open in another tab could still be paid, which would
  # start a second subscription.
  def expire_open_checkout_sessions(customer, check)
    check.call
    Stripe::Checkout::Session.list(customer: customer, status: "open", limit: 10).data.each do |session|
      check.call
      Stripe::Checkout::Session.expire(session.id)
    end
  end

  def refund_invoice(invoice_id)
    Stripe::InvoicePayment.list(invoice: invoice_id, status: "paid").data.each do |invoice_payment|
      payment = invoice_payment.payment
      target = payment.payment_intent ? { payment_intent: payment.payment_intent } : { charge: payment.charge }
      Stripe::Refund.create(target, { idempotency_key: "refund-duplicate-#{invoice_payment.id}" })
    rescue Stripe::InvalidRequestError => error
      raise unless error.code == "charge_already_refunded"
    end
  end

  def promotion_code_id(code, check)
    check.call
    promotion = Stripe::PromotionCode.list(code: code, active: true, limit: 1).data.first
    raise InvalidPromotionCodeError, "No such promotion code: '#{code}'" unless promotion

    promotion.id
  end

  def rescue_connection_errors
    yield
  rescue Stripe::APIConnectionError, Stripe::RateLimitError => error
    raise UnavailableError, error.message
  end
end
