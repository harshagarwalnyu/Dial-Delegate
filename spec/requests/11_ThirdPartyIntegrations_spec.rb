require "rails_helper"

RSpec.describe "Third-party integrations", type: :request do
  def create_account(email, tier:)
    User.create!(first_name: "Pat", last_name: "Tester", email: email, role: "user",
                 subscription_tier: tier, password: TEST_PASSWORD)
  end

  def sign_in(user)
    post "/session", params: { email: user.email, password: TEST_PASSWORD }
  end

  def connect(user, provider, email, **attrs)
    Integration.create!(user: user, provider: provider, account_email: email,
                        access_token: "token-#{email}", refresh_token: "refresh-#{email}",
                        expires_at: 1.hour.from_now, **attrs)
  end

  let(:pro_user) { create_account("pat@example.com", tier: "pro") }
  let(:free_user) { create_account("fran@example.com", tier: "free") }

  describe "GET /integrations" do
    it "shows a Pro user both providers with connect buttons when nothing is connected" do
      sign_in(pro_user)

      get "/integrations"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Connect Google Calendar", "Connect Email", "Not connected")
    end

    it "shows a connected account with its status" do
      connect(pro_user, "google_calendar", "pat.calendar@gmail.com")
      sign_in(pro_user)

      get "/integrations"

      expect(response.body).to include("pat.calendar@gmail.com", "Connected", "Disconnect Google Calendar")
    end

    it "still offers to connect so the user can switch to a different Google account" do
      connect(pro_user, "google_calendar", "pat.calendar@gmail.com")
      sign_in(pro_user)

      get "/integrations"

      expect(response.body).to include("Connect Google Calendar")
    end

    it "only shows the signed-in user's own integrations" do
      connect(free_user, "google_calendar", "fran.calendar@gmail.com")
      sign_in(pro_user)

      get "/integrations"

      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include("fran.calendar@gmail.com")
    end

    it "asks a Free user to upgrade instead of offering to connect" do
      sign_in(free_user)

      get "/integrations"

      expect(response.body).to include("Integrations are a Pro feature", "Upgrade to Pro")
      expect(response.body).not_to include("Connect Google Calendar")
    end

    it "lets a user who dropped to Free still see and disconnect what they connected" do
      connect(free_user, "email", "fran.mail@gmail.com")
      sign_in(free_user)

      get "/integrations"

      expect(response.body).to include("fran.mail@gmail.com", "Disconnect Email", "Upgrade to Pro")
      expect(response.body).not_to include("Connect Email")
    end

    it "sends a signed-out visitor to sign in" do
      get "/integrations"

      expect(response).to redirect_to("/session/new")
    end

    context "when a token has expired" do
      after { Rails.application.config.x.google_token_client = nil }

      it "asks to reconnect when there is no refresh token" do
        integration = connect(pro_user, "google_calendar", "pat.calendar@gmail.com",
                              expires_at: 1.day.ago, refresh_token: nil)
        sign_in(pro_user)

        get "/integrations"

        expect(integration.reload.status).to eq("reconnect_needed")
        expect(response.body).to include("Reconnect needed", "Reconnect Google Calendar")
      end

      it "asks to reconnect when Google says access was revoked" do
        revoked = Object.new
        def revoked.refresh(_integration) = raise(GoogleTokenClient::RevokedError, "invalid_grant")
        Rails.application.config.x.google_token_client = revoked
        integration = connect(pro_user, "google_calendar", "pat.calendar@gmail.com", expires_at: 1.minute.ago)
        sign_in(pro_user)

        get "/integrations"

        expect(integration.reload.status).to eq("reconnect_needed")
        expect(response.body).to include("Reconnect Google Calendar")
      end

      it "refreshes the token and stays connected when Google issues a new one" do
        renewed = Object.new
        def renewed.refresh(_integration) = { access_token: "fresh-token", expires_at: 1.hour.from_now }
        Rails.application.config.x.google_token_client = renewed
        integration = connect(pro_user, "google_calendar", "pat.calendar@gmail.com", expires_at: 1.minute.ago)
        sign_in(pro_user)

        get "/integrations"

        expect(integration.reload).to have_attributes(access_token: "fresh-token", status: "connected")
        expect(response.body).not_to include("Reconnect Google Calendar")
      end

      it "keeps the integration connected and the page working when Google cannot be reached" do
        unreachable = Object.new
        def unreachable.refresh(_integration) = raise(GoogleTokenClient::Error, "connection refused")
        Rails.application.config.x.google_token_client = unreachable
        integration = connect(pro_user, "google_calendar", "pat.calendar@gmail.com", expires_at: 1.minute.ago)
        sign_in(pro_user)

        get "/integrations"

        expect(response).to have_http_status(:ok)
        expect(integration.reload.status).to eq("connected")
      end
    end
  end

  describe "DELETE /integrations/:id" do
    it "disconnects the user's own integration" do
      integration = connect(pro_user, "email", "pat.mail@gmail.com")
      sign_in(pro_user)

      delete "/integrations/#{integration.id}"

      expect(response).to redirect_to("/integrations")
      expect(flash[:notice]).to eq("Email disconnected")
      expect(Integration.exists?(integration.id)).to be(false)
    end

    it "returns not found for another user's integration and keeps it" do
      integration = connect(free_user, "google_calendar", "fran.calendar@gmail.com")
      sign_in(pro_user)

      delete "/integrations/#{integration.id}"

      expect(response).to have_http_status(:not_found)
      expect(Integration.exists?(integration.id)).to be(true)
    end
  end

  describe "connecting through Google OAuth" do
    calendar_scope = "https://www.googleapis.com/auth/calendar.readonly"
    email_scope = "https://www.googleapis.com/auth/gmail.readonly"

    before { OmniAuth.config.test_mode = true }

    after do
      OmniAuth.config.mock_auth.delete(:google_calendar)
      OmniAuth.config.mock_auth.delete(:google_email)
    end

    def google_approves(strategy, email, scopes)
      OmniAuth.config.mock_auth[strategy] = OmniAuth::AuthHash.new(
        provider: strategy.to_s, uid: "uid-#{email}", info: { email: email },
        credentials: { token: "token-#{email}", refresh_token: "refresh-#{email}",
                       expires_at: 1.hour.from_now.to_i, scope: scopes.join(" ") }
      )
    end

    def go_through_google(strategy)
      post "/auth/#{strategy}"
      follow_redirect!
    end

    it "connects Google Calendar and stores the tokens" do
      google_approves(:google_calendar, "pat.calendar@gmail.com", [ calendar_scope ])
      sign_in(pro_user)

      go_through_google(:google_calendar)

      expect(response).to redirect_to("/integrations")
      expect(flash[:notice]).to eq("Google Calendar connected")
      expect(pro_user.integrations.sole).to have_attributes(
        provider: "google_calendar", account_email: "pat.calendar@gmail.com", status: "connected",
        access_token: "token-pat.calendar@gmail.com", refresh_token: "refresh-pat.calendar@gmail.com",
        scopes: calendar_scope
      )
    end

    it "replaces the calendar when a different Google account is connected" do
      connect(pro_user, "google_calendar", "old.account@gmail.com", status: "reconnect_needed")
      google_approves(:google_calendar, "new.account@gmail.com", [ calendar_scope ])
      sign_in(pro_user)

      go_through_google(:google_calendar)

      expect(pro_user.integrations.sole).to have_attributes(account_email: "new.account@gmail.com", status: "connected")
    end

    it "connects email as the email provider" do
      google_approves(:google_email, "pat.mail@gmail.com", [ "email", email_scope ])
      sign_in(pro_user)

      go_through_google(:google_email)

      expect(flash[:notice]).to eq("Email connected")
      expect(pro_user.integrations.sole.provider).to eq("email")
    end

    it "refuses email access granted without the read permission" do
      google_approves(:google_email, "pat.mail@gmail.com", [ "openid", "email" ])
      sign_in(pro_user)

      go_through_google(:google_email)

      expect(response).to redirect_to("/integrations")
      expect(flash[:alert]).to eq("Email access needs read permission")
      expect(pro_user.integrations).to be_empty
    end

    it "says the integration was not connected when the user denies access" do
      OmniAuth.config.mock_auth[:google_calendar] = :access_denied
      sign_in(pro_user)

      go_through_google(:google_calendar)
      follow_redirect!

      expect(response).to redirect_to("/integrations")
      expect(flash[:alert]).to eq("Google Calendar was not connected")
      expect(pro_user.integrations).to be_empty
    end

    # The gate in front of OmniAuth stops Free users first; this is the second check, at the callback.
    it "does not let a Free user who reaches the callback connect" do
      google_approves(:google_calendar, "fran.calendar@gmail.com", [ calendar_scope ])
      sign_in(free_user)

      get "/auth/google_calendar/callback"

      expect(response).to redirect_to("/integrations")
      expect(flash[:alert]).to eq("Integrations are a Pro feature")
      expect(free_user.integrations).to be_empty
    end
  end

  # Test mode off, so the real Google strategy answers: reaching it would redirect to accounts.google.com.
  describe "starting the Google consent flow" do
    around do |example|
      OmniAuth.config.test_mode = false
      example.run
    ensure
      OmniAuth.config.test_mode = true
    end

    %w[google_calendar google_email].each do |strategy|
      context "with /auth/#{strategy}" do
        it "sends a Free user back to integrations before reaching Google" do
          sign_in(free_user)

          post "/auth/#{strategy}"

          expect(response).to redirect_to("/integrations")
          expect(flash[:alert]).to eq("Integrations are a Pro feature")
        end

        it "sends a signed-out visitor to sign in before reaching Google" do
          post "/auth/#{strategy}"

          expect(response).to redirect_to("/session/new")
          expect(flash[:alert]).to eq("Please sign in")
        end

        it "sends a Pro user on to Google's consent screen" do
          sign_in(pro_user)

          post "/auth/#{strategy}"

          expect(response).to have_http_status(:redirect)
          expect(response.location).to start_with("https://accounts.google.com/")
        end
      end
    end

    # OmniAuth ignores case and a trailing slash when it matches the path, so the gate must too.
    [ "/auth/GOOGLE_CALENDAR", "/auth/google_calendar/", "/auth/Google_Email/" ].each do |path|
      it "sends a Free user back to integrations from #{path}" do
        sign_in(free_user)

        post path

        expect(response).to redirect_to("/integrations")
        expect(flash[:alert]).to eq("Integrations are a Pro feature")
      end
    end
  end
end
