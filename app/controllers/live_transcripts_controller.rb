class LiveTranscriptsController < ApplicationController
  before_action :require_login

  def show
    owned_requests = CallRequest.where(user_id: current_user.id).select(:id)
    @call = Call.find_by(id: params[:call_id], call_request_id: owned_requests)
    return render html: helpers.tag.p("Call not found"), status: :not_found unless @call

    @pro_access = current_user.subscription_tier == "pro"
    return unless @pro_access

    @transcript = Transcript.find_by(call_id: @call.id)
  end
end
