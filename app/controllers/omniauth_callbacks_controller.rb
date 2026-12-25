class OmniauthCallbacksController < ApplicationController
  before_action :require_login
  before_action :require_pro_tier, only: :create

  def create
    auth = request.env["omniauth.auth"]
    provider = Integration::STRATEGIES.key(params[:strategy])
    name = Integration::NAMES.fetch(provider)
    granted = auth.credentials.scope.to_s.split

    unless granted.include?(Integration::REQUIRED_SCOPES.fetch(provider))
      return redirect_to integrations_path, alert: "#{name} access needs read permission"
    end

    # One integration per provider: connecting again, even as another Google account, replaces it.
    integration = current_user.integrations.find_or_initialize_by(provider: provider)
    integration.update!(
      account_email: auth.info.email,
      scopes: granted.join(" "),
      access_token: auth.credentials.token,
      refresh_token: auth.credentials.refresh_token,
      expires_at: auth.credentials.expires_at && Time.zone.at(auth.credentials.expires_at),
      status: "connected"
    )
    redirect_to integrations_path, notice: "#{name} connected"
  end

  def failure
    name = Integration::NAMES.fetch(Integration::STRATEGIES.key(params[:strategy]), "The integration")
    redirect_to integrations_path, alert: "#{name} was not connected"
  end

  private

  def require_pro_tier
    return if current_user.pro?

    redirect_to integrations_path, alert: "Integrations are a Pro feature"
  end
end
