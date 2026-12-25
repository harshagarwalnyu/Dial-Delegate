# Step definitions for features/11_ThirdPartyIntegrations.feature.
#
# OAuth 2.0: Google sign-in is simulated with OmniAuth's test mode, so no request
# leaves the test run. The app registers two strategies from omniauth-google-oauth2
# (see docs/11_ThirdPartyIntegrations.md, "OAuth 2.0 setup"):
#   :google_calendar -> calendar.readonly -> saved as provider "google_calendar"
#   :google_email    -> gmail.readonly    -> saved as provider "email"
#
# Token refresh: the app calls Rails.application.config.x.google_token_client,
# so the revoked-token scenario swaps in a fake client instead of hitting Google.
#
# View contract: each provider card is wrapped in an element with
# data-integration="<display name>", e.g. data-integration="Google Calendar".

CALENDAR_SCOPE = "https://www.googleapis.com/auth/calendar.readonly".freeze
EMAIL_READ_SCOPE = "https://www.googleapis.com/auth/gmail.readonly".freeze

INTEGRATION_PROVIDERS = {
  "Google Calendar" => "google_calendar",
  "Email" => "email"
}.freeze

# Behaves like Google's token endpoint after the user removed the app's access
# from their Google account: every refresh attempt fails with invalid_grant.
class RevokedGoogleTokenClient
  def refresh(_integration)
    raise GoogleTokenClient::RevokedError, "invalid_grant"
  end
end

def mock_google_sign_in(strategy, email:, scopes:)
  OmniAuth.config.test_mode = true
  OmniAuth.config.mock_auth[strategy] = OmniAuth::AuthHash.new(
    provider: strategy.to_s,
    uid: "google-uid-#{email}",
    info: { email: email },
    credentials: {
      token: "access-token-for-#{email}",
      refresh_token: "refresh-token-for-#{email}",
      expires_at: 1.hour.from_now.to_i,
      scope: scopes.join(" ")
    }
  )
end

def connect_integration_for(user, provider:, email:)
  Integration.create!(
    user: user,
    provider: provider,
    account_email: email,
    scopes: provider == "google_calendar" ? CALENDAR_SCOPE : EMAIL_READ_SCOPE,
    access_token: "access-token-for-#{email}",
    refresh_token: "refresh-token-for-#{email}",
    expires_at: 1.hour.from_now,
    status: "connected"
  )
end

def integration_card(display_name)
  find("[data-integration='#{display_name}']")
end

After do
  if defined?(OmniAuth)
    OmniAuth.config.mock_auth.delete(:google_calendar)
    OmniAuth.config.mock_auth.delete(:google_email)
  end
  Rails.application.config.x.google_token_client = nil
end

# ---------- Sign-in by subscription tier ----------

Given("I am signed in as a {word} tier user") do |tier|
  @current_user = create_user_with_role("user")
  @current_user.update!(subscription_tier: tier.downcase)
  visit "/session/new"
  fill_in "Email", with: @current_user.email
  fill_in "Password", with: TEST_PASSWORD
  click_button "Sign in"
end

# ---------- Simulated Google consent screen ----------

Given("Google will approve calendar access for {string}") do |email|
  mock_google_sign_in(:google_calendar, email: email, scopes: [ CALENDAR_SCOPE ])
end

Given("Google will approve email access for {string}") do |email|
  mock_google_sign_in(:google_email, email: email, scopes: [ EMAIL_READ_SCOPE ])
end

Given("Google will approve email access for {string} without the read permission") do |email|
  mock_google_sign_in(:google_email, email: email, scopes: [ "openid", "email" ])
end

Given("Google will deny access") do
  OmniAuth.config.test_mode = true
  OmniAuth.config.mock_auth[:google_calendar] = :access_denied
  OmniAuth.config.mock_auth[:google_email] = :access_denied
end

# ---------- Existing integrations ----------

Given("my Google Calendar is already connected as {string}") do |email|
  @integration = connect_integration_for(@current_user, provider: "google_calendar", email: email)
end

Given("my email account is already connected as {string}") do |email|
  @integration = connect_integration_for(@current_user, provider: "email", email: email)
end

Given("another user has connected Google Calendar as {string}") do |email|
  @other_user = User.create!(
    first_name: "Other",
    last_name: "Customer",
    email: "other.customer@example.com",
    role: "user",
    subscription_tier: "pro",
    password: TEST_PASSWORD
  )
  @other_integration = connect_integration_for(@other_user, provider: "google_calendar", email: email)
end

Given("my Google Calendar access token has expired and there is no refresh token") do
  @integration.update!(expires_at: 1.day.ago, refresh_token: nil)
end

Given("I revoked the app's access from my Google account") do
  # The token is due for a refresh and still has a refresh token, so the app
  # will call Google; Google then rejects the refresh with invalid_grant.
  @integration.update!(expires_at: 1.minute.ago)
  Rails.application.config.x.google_token_client = RevokedGoogleTokenClient.new
end

# ---------- Requests outside the UI ----------

When("I send a request to disconnect the other user's integration") do
  page.driver.submit :delete, "/integrations/#{@other_integration.id}", {}
end

# ---------- Assertions ----------

Then("the {string} integration should show the account {string}") do |display_name, email|
  expect(integration_card(display_name)).to have_content(email)
end

Then("the {string} integration should have the status {string}") do |display_name, status|
  expect(integration_card(display_name)).to have_content(status)
end

Then("the {string} integration should be saved as {string}") do |display_name, status|
  provider = INTEGRATION_PROVIDERS.fetch(display_name)
  expect(Integration.find_by!(user: @current_user, provider: provider).status).to eq(status)
end

Then("I should have {int} {string} integration(s)") do |count, provider|
  expect(Integration.where(user: @current_user, provider: provider).count).to eq(count)
end

Then("the other user should still have {int} {string} integration(s)") do |count, provider|
  expect(Integration.where(user: @other_user, provider: provider).count).to eq(count)
end

Then("the Google Calendar access token should be stored as ciphertext in the database") do
  integration = Integration.find_by!(user: @current_user, provider: "google_calendar")
  plaintext = integration.access_token

  # Read the column exactly as stored, bypassing Active Record's decryption.
  stored = Integration.connection.select_value(
    Integration.where(id: integration.id).select(:access_token).to_sql
  )

  expect(integration.encrypted_attribute?(:access_token)).to be(true)
  expect(ActiveRecord::Encryption.encryptor.encrypted?(stored)).to be(true)
  expect(stored).not_to include(plaintext)
end

Then("I should see an {string} link") do |link_text|
  expect(page).to have_link(link_text)
end

Then("the other user's integration should still exist") do
  expect(Integration.exists?(@other_integration.id)).to be(true)
end
