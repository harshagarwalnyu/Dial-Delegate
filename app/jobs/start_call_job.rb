class StartCallJob < ApplicationJob
  queue_as :default

  def perform(call_request)
    # The calendar can move a booked call after this job was queued.
    if call_request.scheduled_time&.future?
      self.class.set(wait_until: call_request.scheduled_time).perform_later(call_request)
    else
      CallAgent.start(call_request)
    end
  end
end
