require "net/http"

class GoogleTokenClient
  class Error < StandardError; end
  # Google answered invalid_grant: the user revoked access or the refresh token is no longer valid.
  class RevokedError < Error; end

  TOKEN_URI = URI("https://oauth2.googleapis.com/token")

  def initialize(client_id: ENV["GOOGLE_CLIENT_ID"], client_secret: ENV["GOOGLE_CLIENT_SECRET"])
    @client_id = client_id
    @client_secret = client_secret
  end

  def refresh(integration)
    form = URI.encode_www_form(client_id: @client_id, client_secret: @client_secret,
                               refresh_token: integration.refresh_token, grant_type: "refresh_token")
    # Short timeouts: this runs while the integrations page loads.
    response = Net::HTTP.start(TOKEN_URI.host, TOKEN_URI.port, use_ssl: true, open_timeout: 5, read_timeout: 5) do |http|
      http.post(TOKEN_URI.path, form, "Content-Type" => "application/x-www-form-urlencoded")
    end
    body = JSON.parse(response.body)
    raise RevokedError, "invalid_grant" if body["error"] == "invalid_grant"
    raise Error, "Google token refresh failed with #{response.code}" unless response.code == "200"

    { access_token: body["access_token"], expires_at: body["expires_in"].to_i.seconds.from_now }
  rescue JSON::ParserError, SocketError, SystemCallError, Timeout::Error => e
    raise Error, e.message
  end
end
