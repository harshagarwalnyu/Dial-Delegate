module Webhooks
  # Receives Stripe's webhooks. Stripe is not a signed-in browser, so this
  # controller has no session, CSRF check or browser-version check; the
  # Stripe-Signature header is what proves the request came from Stripe.
  class StripeController < ActionController::API
    def create
      Subscriptions::WebhookHandler.new(
        payload: request.raw_post,
        signature: request.headers["Stripe-Signature"],
        secret: Rails.application.config.x.stripe_webhook_secret
      ).call
      head :ok
    rescue Subscriptions::WebhookHandler::InvalidSignatureError
      head :bad_request
    rescue StandardError => error
      Rails.error.report(error)
      head :internal_server_error
    end
  end
end
