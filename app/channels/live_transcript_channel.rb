class LiveTranscriptChannel < ActionCable::Channel::Base
  def subscribed
    call = authorized_active_call
    return reject unless call

    stream_for call
  end

  def sync
    call = authorized_active_call
    return unless call

    transcript = Transcript.find_by(call_id: call.id)
    transcript&.timestamped_segments&.each { |segment| transmit(segment) }
  end
  private
  def authorized_active_call
    user = User.find_by(id: current_user&.id)
    return unless user&.subscription_tier == "pro"

    owned_requests = CallRequest.where(user_id: user.id).select(:id)
    Call.find_by(id: params[:call_id], call_request_id: owned_requests, end_time: nil)
  end
end
