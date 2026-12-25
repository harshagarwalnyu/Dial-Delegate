class Integration < ApplicationRecord
  NAMES = { "google_calendar" => "Google Calendar", "email" => "Email" }.freeze
  PROVIDERS = NAMES.keys.freeze
  # "Not connected" is never stored: it means the user has no record for that provider.
  STATUSES = %w[connected reconnect_needed].freeze
  # OmniAuth strategy that connects each provider (see config/initializers/omniauth.rb).
  STRATEGIES = { "google_calendar" => "google_calendar", "email" => "google_email" }.freeze
  # Read access each provider must be granted; Google lets the user untick it on the consent screen.
  REQUIRED_SCOPES = {
    "google_calendar" => "https://www.googleapis.com/auth/calendar.readonly",
    "email" => "https://www.googleapis.com/auth/gmail.readonly"
  }.freeze

  belongs_to :user

  encrypts :access_token, :refresh_token

  validates :provider, inclusion: { in: PROVIDERS }
  validates :provider, uniqueness: { scope: :user_id, message: "is already connected" }
  validates :status, inclusion: { in: STATUSES }

  def name
    NAMES.fetch(provider)
  end

  def refresh_if_expired(client)
    return unless expired?
    return mark_reconnect_needed if refresh_token.blank?

    renewed = client.refresh(self)
    update!(access_token: renewed[:access_token], expires_at: renewed[:expires_at], status: "connected")
  rescue GoogleTokenClient::RevokedError
    mark_reconnect_needed
  end

  private

  def expired?
    expires_at.present? && expires_at <= Time.current
  end

  def mark_reconnect_needed
    update!(status: "reconnect_needed")
  end
end
