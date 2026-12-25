class UpdatePreferencesController < ApplicationController
  before_action :require_login
  before_action :load_update_preference
  def show
  end

  def update
    if @preference.update(preference_params)
      redirect_to update_preferences_path, status: :see_other
    else
      render :show, status: 422
    end
  end

  private

  def preference_params
    params.require(:update_preference).permit(:recap_frequency, :completed_calls, :failed_calls)
  end
  def load_update_preference
    @preference = UpdatePreference.find_or_initialize_by(user_id: current_user.id)
  end
end
