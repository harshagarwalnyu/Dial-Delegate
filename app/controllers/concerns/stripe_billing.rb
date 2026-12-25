# Gives controllers the app's Stripe client. Tests set
# Rails.application.config.x.stripe_client to a fake client.
module StripeBilling
  extend ActiveSupport::Concern

  private

  def stripe_client
    Rails.application.config.x.stripe_client || StripeClient.new
  end
end
