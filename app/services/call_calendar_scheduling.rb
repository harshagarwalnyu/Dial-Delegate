class CallCalendarScheduling
  BOOKING_SCOPES = %w[
    https://www.googleapis.com/auth/calendar.events
    https://www.googleapis.com/auth/calendar.freebusy
  ].freeze

  def self.booking_allowed?(integration)
    return false unless integration&.provider == "google_calendar" && integration.status == "connected"

    granted_scopes = integration.scopes.to_s.split
    BOOKING_SCOPES.all? { |scope| granted_scopes.include?(scope) }
  end
  def self.slot_available?(calendar, starts_at:)
    calendar.busy_between(
      starts_at: starts_at,
      ends_at: starts_at + 30.minutes
    ).empty?
  end

  class ProviderUnavailable < StandardError; end
  class SlotUnavailable < StandardError; end
  class RequestCancelled < StandardError; end
  class AlreadyScheduled < StandardError; end

  def self.book!(call_request, calendar:, starts_at:)
    raise ProviderUnavailable unless calendar
    owner = call_request.user
    owner.with_lock do
      call_request.reload(lock: true)
      raise RequestCancelled if call_request.status == "cancelled"
      raise AlreadyScheduled if call_request.scheduled_time.present?

      overlapping_booking = owner.call_requests.where.not(calendar_event_id: nil) # A newly created event may take time to appear in the provider's availability.
        .where("scheduled_time > ? AND scheduled_time < ?", starts_at - 30.minutes, starts_at + 30.minutes)
        .exists?
      raise SlotUnavailable if overlapping_booking || !slot_available?(calendar, starts_at: starts_at)

      event_id = calendar.create_event(
        starts_at: starts_at,
        ends_at: starts_at + 30.minutes,
        title: call_request.task_description
      )
      raise ProviderUnavailable if event_id.blank?

      call_request.update!(scheduled_time: starts_at, calendar_event_id: event_id)
    end
  end
  def self.apply_provider_change!(event_id:, starts_at:)
    raise ArgumentError, "Calendar event ID is required" if event_id.blank?
    call_request = CallRequest.find_by!(calendar_event_id: event_id)
    call_request.update!(scheduled_time: starts_at)
  end
end
