require_relative "../../lib/middleware/pro_integration_gate"

# Two Google strategies, one per integration, because each asks for a different scope.
# The callbacks save them as Integration providers "google_calendar" and "email".
Rails.application.config.middleware.use OmniAuth::Builder do
  client = [ ENV["GOOGLE_CLIENT_ID"], ENV["GOOGLE_CLIENT_SECRET"] ]
  # offline + consent so Google returns a refresh token every time.
  options = { access_type: "offline", prompt: "consent" }

  provider :google_oauth2, *client, name: :google_calendar,
           scope: "email,https://www.googleapis.com/auth/calendar.readonly", **options
  provider :google_oauth2, *client, name: :google_email,
           scope: "email,https://www.googleapis.com/auth/gmail.readonly", **options
end
# Only signed-in Pro users may start a connection (see lib/middleware/pro_integration_gate.rb).
Rails.application.config.middleware.insert_before OmniAuth::Builder, ProIntegrationGate

# Denied consent goes to /auth/failure in every environment instead of raising in development.
OmniAuth.config.on_failure = ->(env) { OmniAuth::FailureEndpoint.new(env).redirect_to_failure }
