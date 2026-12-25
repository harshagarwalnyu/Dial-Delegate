require "rails_helper"

RSpec.describe GoogleTokenClient do
  let(:integration) { instance_double(Integration, refresh_token: "refresh-123") }
  let(:client) { described_class.new(client_id: "id", client_secret: "secret") }
  let(:http) { instance_double(Net::HTTP) }

  before do
    allow(Net::HTTP).to receive(:start).and_yield(http)
  end

  def google_answers(status, body)
    response = instance_double(Net::HTTPResponse, code: status.to_s, body: body.to_json)
    allow(http).to receive(:post).and_return(response)
  end

  it "exchanges the refresh token for a new access token" do
    google_answers(200, { access_token: "new-token", expires_in: 3600 })

    renewed = client.refresh(integration)

    expect(renewed[:access_token]).to eq("new-token")
    expect(renewed[:expires_at]).to be_within(5.seconds).of(1.hour.from_now)
    expect(http).to have_received(:post).with(
      "/token",
      URI.encode_www_form(client_id: "id", client_secret: "secret", refresh_token: "refresh-123",
                          grant_type: "refresh_token"),
      "Content-Type" => "application/x-www-form-urlencoded"
    )
  end

  it "gives up after a few seconds instead of hanging the page when Google is slow" do
    google_answers(200, { access_token: "new-token", expires_in: 3600 })

    client.refresh(integration)

    expect(Net::HTTP).to have_received(:start).with(
      "oauth2.googleapis.com", 443, use_ssl: true, open_timeout: 5, read_timeout: 5
    )
  end

  it "raises RevokedError when Google answers invalid_grant" do
    google_answers(400, { error: "invalid_grant" })

    expect { client.refresh(integration) }.to raise_error(GoogleTokenClient::RevokedError)
  end

  it "raises a plain error for any other failure, so the integration is not marked revoked" do
    google_answers(500, { error: "backend_error" })

    expect { client.refresh(integration) }.to raise_error(GoogleTokenClient::Error)
  end

  it "turns a network failure into a plain error" do
    allow(http).to receive(:post).and_raise(SocketError, "getaddrinfo failed")

    expect { client.refresh(integration) }.to raise_error(GoogleTokenClient::Error, /getaddrinfo/)
  end
end
