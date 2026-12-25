require "rails_helper"

RSpec.describe Integration, type: :model do
  let(:user) { User.create!(first_name: "Pat", last_name: "Pro", email: "pat@example.com", role: "user", password: TEST_PASSWORD) }

  def build_integration(**attrs)
    Integration.new({
      user: user,
      provider: "google_calendar",
      account_email: "pat.calendar@gmail.com",
      scopes: "https://www.googleapis.com/auth/calendar.readonly",
      access_token: "ya29.access",
      refresh_token: "1//refresh",
      expires_at: 1.hour.from_now
    }.merge(attrs))
  end

  describe "provider" do
    %w[google_calendar email].each do |provider|
      it "accepts #{provider}" do
        expect(build_integration(provider: provider)).to be_valid
      end
    end

    it "rejects a provider we do not support" do
      integration = build_integration(provider: "outlook")

      expect(integration).not_to be_valid
      expect(integration.errors.full_messages).to include("Provider is not included in the list")
    end
  end

  describe "status" do
    it "starts as connected" do
      expect(build_integration.status).to eq("connected")
    end

    it "accepts reconnect_needed" do
      expect(build_integration(status: "reconnect_needed")).to be_valid
    end

    it "does not store not connected, which only means there is no record" do
      expect(build_integration(status: "not_connected")).not_to be_valid
    end
  end

  it "belongs to a user" do
    expect(build_integration(user: nil)).not_to be_valid
  end

  it "allows one integration per provider for each user" do
    build_integration.save!
    duplicate = build_integration(account_email: "other@gmail.com")

    expect(duplicate).not_to be_valid
    expect(duplicate.errors.full_messages).to include("Provider is already connected")
  end

  it "lets two users connect the same provider" do
    build_integration.save!
    other = User.create!(first_name: "Sam", last_name: "Other", email: "sam@example.com", role: "user", password: TEST_PASSWORD)

    expect(build_integration(user: other)).to be_valid
  end

  describe "tokens" do
    def raw_column(integration, column)
      Integration.connection.select_value(
        Integration.where(id: integration.id).select(column).to_sql
      )
    end

    it "stores the access token encrypted in the database" do
      integration = build_integration(access_token: "ya29.secret-access")
      integration.save!

      expect(raw_column(integration, :access_token)).not_to include("ya29.secret-access")
      expect(integration.reload.access_token).to eq("ya29.secret-access")
    end

    it "stores the refresh token encrypted in the database" do
      integration = build_integration(refresh_token: "1//secret-refresh")
      integration.save!

      expect(raw_column(integration, :refresh_token)).not_to include("1//secret-refresh")
      expect(integration.reload.refresh_token).to eq("1//secret-refresh")
    end
  end

  describe "#refresh_if_expired" do
    # Stands in for GoogleTokenClient: records calls and returns or raises what it is told.
    class FakeTokenClient
      attr_reader :calls

      def initialize(result: nil, error: nil)
        @result = result
        @error = error
        @calls = 0
      end

      def refresh(_integration)
        @calls += 1
        raise @error if @error

        @result
      end
    end

    it "leaves a token that has not expired alone" do
      integration = build_integration(expires_at: 1.hour.from_now)
      integration.save!
      client = FakeTokenClient.new

      integration.refresh_if_expired(client)

      expect(client.calls).to eq(0)
      expect(integration.reload.status).to eq("connected")
    end

    it "renews an expired token with the refresh token" do
      integration = build_integration(expires_at: 1.minute.ago)
      integration.save!
      new_expiry = 1.hour.from_now.change(usec: 0)
      client = FakeTokenClient.new(result: { access_token: "ya29.renewed", expires_at: new_expiry })

      integration.refresh_if_expired(client)

      integration.reload
      expect(integration.access_token).to eq("ya29.renewed")
      expect(integration.expires_at).to eq(new_expiry)
      expect(integration.status).to eq("connected")
    end

    it "marks an expired token with no refresh token as needing a reconnect" do
      integration = build_integration(expires_at: 1.minute.ago, refresh_token: nil)
      integration.save!
      client = FakeTokenClient.new

      integration.refresh_if_expired(client)

      expect(client.calls).to eq(0)
      expect(integration.reload.status).to eq("reconnect_needed")
    end

    it "marks the integration as needing a reconnect when Google says access was revoked" do
      integration = build_integration(expires_at: 1.minute.ago)
      integration.save!
      client = FakeTokenClient.new(error: GoogleTokenClient::RevokedError.new("invalid_grant"))

      integration.refresh_if_expired(client)

      expect(integration.reload.status).to eq("reconnect_needed")
      expect(integration.access_token).to eq("ya29.access")
    end
  end

  it "is deleted with its user" do
    build_integration.save!

    expect { user.destroy }.to change(Integration, :count).by(-1)
  end
end
