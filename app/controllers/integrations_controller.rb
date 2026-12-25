class IntegrationsController < ApplicationController
  before_action :require_login

  def index
    client = Rails.application.config.x.google_token_client || GoogleTokenClient.new
    integrations = current_user.integrations.to_a
    integrations.each do |integration|
      integration.refresh_if_expired(client)
    rescue GoogleTokenClient::Error
      # Google could not be reached: keep the current status and try again on the next visit.
    end
    @integrations = integrations.index_by(&:provider)
  end

  def destroy
    integration = current_user.integrations.find(params[:id])
    integration.destroy!
    redirect_to integrations_path, notice: "#{integration.name} disconnected"
  end
end
