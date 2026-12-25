module Subscriptions
  # Verifies a Stripe webhook and applies subscription events to the user's
  # Subscription and users.subscription_tier. The event id is stored in the
  # same transaction as the update: if the update fails, both roll back and
  # Stripe's retry is processed; once committed, repeats are skipped.
  class WebhookHandler
    class InvalidSignatureError < StandardError; end
    class UnknownUserError < StandardError; end
    class DuplicateSubscriptionError < StandardError; end
    class MissingBillingPeriodError < StandardError; end

    SUBSCRIPTION_EVENTS = %w[
      customer.subscription.created
      customer.subscription.updated
      customer.subscription.deleted
    ].freeze

    # Stripe status => local status. incomplete (the first payment waits for
    # confirmation, e.g. 3D Secure) stays pending, so a later active event can
    # still apply. Anything else (canceled, incomplete_expired, ...) is stored
    # as canceled, which is final.
    LOCAL_STATUSES = {
      "active" => "active",
      "trialing" => "active",
      "past_due" => "past_due",
      "unpaid" => "past_due",
      "incomplete" => "incomplete"
    }.freeze

    def initialize(payload:, signature:, secret:, stripe_client: Rails.application.config.x.stripe_client || StripeClient.new)
      @payload = payload
      @signature = signature
      @secret = secret
      @stripe_client = stripe_client
    end

    def call
      event = verified_event
      return :duplicate if StripeWebhookEvent.exists?(stripe_event_id: event[:id])

      # Calls Stripe before the transaction, so a slow response does not
      # keep the database transaction open.
      discount = discount_for(event)
      cancel_duplicate_subscription(event)

      result = nil
      ActiveRecord::Base.transaction do
        StripeWebhookEvent.create!(stripe_event_id: event[:id], event_type: event[:type], processed_at: Time.current)
        result = apply(event, discount)
      end
      result
    rescue ActiveRecord::RecordNotUnique
      :duplicate
    end

    private

    def verified_event
      raise InvalidSignatureError, "Missing signature or secret" if @signature.blank? || @secret.blank?

      Stripe::Webhook.construct_event(@payload, @signature, @secret)
      JSON.parse(@payload, symbolize_names: true)
    rescue Stripe::SignatureVerificationError, JSON::ParserError => error
      raise InvalidSignatureError, error.message
    end

    def discount_for(event)
      return unless SUBSCRIPTION_EVENTS.include?(event[:type])

      stripe_subscription = event.dig(:data, :object)
      @stripe_client.subscription_discount(stripe_subscription[:id]) if stripe_subscription[:discounts].present?
    end

    # A second Stripe subscription for a user who already has one is canceled
    # and refunded in Stripe before the event is recorded, so if Stripe cannot
    # be reached the event is retried. Events for a subscription Stripe has
    # already ended are left alone.
    def cancel_duplicate_subscription(event)
      return unless SUBSCRIPTION_EVENTS.include?(event[:type]) && !event[:type].end_with?(".deleted")

      stripe_subscription = event.dig(:data, :object)
      return unless LOCAL_STATUSES.key?(stripe_subscription[:status])

      subscription = user_for(stripe_subscription)&.subscription
      return unless subscription && replaces_billing_subscription?(subscription, stripe_subscription)

      @stripe_client.cancel_duplicate_subscription(stripe_subscription[:id])
    end

    def apply(event, discount)
      return :ignored unless SUBSCRIPTION_EVENTS.include?(event[:type])

      stripe_subscription = event.dig(:data, :object)
      user = user_for(stripe_subscription)
      return ignore(UnknownUserError, "No user for Stripe subscription #{stripe_subscription[:id]}", event) unless user

      subscription = user.subscription || user.build_subscription
      event_created_at = Time.zone.at(event[:created].to_i)
      return :stale if stale?(subscription, stripe_subscription, event_created_at)

      if replaces_billing_subscription?(subscription, stripe_subscription)
        return ignore(DuplicateSubscriptionError,
                      "User #{user.id} already has Stripe subscription #{subscription.stripe_subscription_id}; " \
                      "#{stripe_subscription[:id]} was canceled and refunded", event)
      end

      attributes = subscription_attributes(stripe_subscription, discount, deleted: event[:type].end_with?(".deleted"))
      subscription.update!(attributes.merge(stripe_event_created_at: event_created_at))
      user.update!(subscription_tier: subscription.grants_pro? ? "pro" : "free")
      :processed
    end

    # The checkout tags the subscription with the user id; a subscription made
    # in the Stripe dashboard is matched by the Stripe customer saved on the user.
    def user_for(stripe_subscription)
      User.find_by(id: stripe_subscription.dig(:metadata, :user_id)) ||
        (User.find_by(stripe_customer_id: stripe_subscription[:customer]) if stripe_subscription[:customer].present?)
    end

    # Stripe does not deliver events in order. An event for the stored
    # subscription is skipped when it is older than the last one applied, or
    # when Stripe has already deleted that subscription, which is final.
    def stale?(subscription, stripe_subscription, event_created_at)
      return false unless subscription.stripe_subscription_id == stripe_subscription[:id]

      subscription.canceled? ||
        (subscription.stripe_event_created_at.present? && event_created_at < subscription.stripe_event_created_at)
    end

    # A user has one subscription row. Events for a different Stripe
    # subscription only replace it once the stored one has been canceled.
    def replaces_billing_subscription?(subscription, stripe_subscription)
      subscription.persisted? && !subscription.canceled? &&
        subscription.stripe_subscription_id != stripe_subscription[:id]
    end

    # Answering 200 stops Stripe retrying an event the app can never apply;
    # the report leaves a trace to look into.
    def ignore(error_class, message, event)
      Rails.error.report(error_class.new("#{message} (event #{event[:id]})"), handled: true, severity: :warning)
      :ignored
    end

    def subscription_attributes(stripe_subscription, discount, deleted:)
      {
        plan_tier: "pro",
        status: deleted ? "canceled" : LOCAL_STATUSES.fetch(stripe_subscription[:status], "canceled"),
        stripe_customer_id: stripe_subscription[:customer],
        stripe_subscription_id: stripe_subscription[:id],
        current_period_start: period_date(stripe_subscription, :current_period_start),
        renewal_date: period_date(stripe_subscription, :current_period_end),
        price: monthly_price(stripe_subscription, discount),
        discount_code: discount&.code,
        cancel_at_period_end: !deleted && stripe_subscription[:cancel_at_period_end]
      }
    end

    # Since API version 2026-02-25.clover the billing period is on each
    # subscription item. A missing date raises: the event rolls back, the
    # controller reports it and answers 500, and Stripe retries, instead of a
    # Pro user being saved without a billing period.
    def period_date(stripe_subscription, field)
      timestamp = stripe_subscription.dig(:items, :data, 0, field)
      unless timestamp
        raise MissingBillingPeriodError, "Stripe subscription #{stripe_subscription[:id]} has no #{field} on its first item"
      end

      Time.at(timestamp).utc.to_date
    end

    def monthly_price(stripe_subscription, discount)
      cents = stripe_subscription.dig(:items, :data, 0, :price, :unit_amount).to_i
      percent_off = discount&.percent_off.to_i
      (BigDecimal(cents) * (100 - percent_off) / 10_000).round(2)
    end
  end
end
