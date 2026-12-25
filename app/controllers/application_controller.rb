class ApplicationController < ActionController::Base
  include Pundit::Authorization

  allow_browser versions: :modern
  stale_when_importmap_changes
  helper_method :current_user
  before_action :end_suspended_session

  before_action :set_current_request_details
  rescue_from Pundit::NotAuthorizedError, with: :refuse_access

  private

  def current_user
    @current_user ||= User.find_by(id: session[:user_id])
  end

  # Suspending an account also signs it out of sessions that were already open.
  def end_suspended_session
    return unless current_user&.suspended?

    reset_session
    @current_user = nil
    redirect_to new_session_path, alert: "Your account is suspended"
  end

  def require_login
    return if current_user

    redirect_to new_session_path, alert: "Please sign in"
  end

  def require_staff
    return if %w[employee admin].include?(current_user.role)

    redirect_to root_path, alert: "You are not authorized to view that page"
  end

  def set_current_request_details
    Current.user = current_user
    Current.ip_address = request.remote_ip
    Current.user_agent = request.user_agent
  end

  def refuse_access
    redirect_to root_path, alert: "You are not authorized to view that page"
  end
end
