class PublishCallUpdateJob < ApplicationJob
  queue_as :default

  def perform(call_id)
    call = Call.find_by(id: call_id)
    return unless call&.end_time

    request = CallRequest.find_by(id: call.call_request_id)
    return unless request

    preference = UpdatePreference.find_by(user_id: request.user_id)
    case call.update_alert_outcome
    when "completed"
      return unless preference&.completed_calls

      outcome = "Completed"
    when "failed"
      return unless preference&.failed_calls

      outcome = "Failed"
    else
      return
    end

    title = "#{request.task_description} — #{outcome}"
    alert = UserUpdate.create_or_find_by!(
      user_id: request.user_id,
      deduplication_key: "call:#{call.id}"
    ) do |update|
      update.title = title
    end

    alert.update!(title: title) if alert.title != title
  end
end
