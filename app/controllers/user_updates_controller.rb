class UserUpdatesController < ApplicationController
  before_action :require_login

  def index
    @updates = UserUpdate.where(user_id: current_user.id).order(created_at: :desc)
  end
end
