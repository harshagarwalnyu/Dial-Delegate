# Runs one call attempt from dialling to the final result: streams the
# transcript, bills the minutes, and completes, retries or fails the request.
class CallAgent
  RETRY_DELAY = 1.hour
  UNBILLED_OUTCOMES = %w[no_answer failed].freeze

  class Cancelled < StandardError; end

  # Starts the first attempt of a confirmed request. Safe to run twice: only
  # the run that claims the request places a call.
  def self.start(call_request, provider: CallProviders::Simulated.new)
    call = call_request.with_lock do
      next if call_request.call_started? || call_request.finished? || call_request.confirmed_at.nil?

      call_request.update!(call_started: true, status: "in_progress")
      call_request.calls.create!(start_time: Time.current)
    end
    new(call, provider: provider).run if call
  end

  def initialize(call, provider: CallProviders::Simulated.new)
    @call = call
    @request = call.call_request
    @provider = provider
  end

  def run
    return if @call.end_time.present?

    business = business_to_call
    return finish("failed", "No phone number is known for #{@request.provider_name}") unless business

    @call.update!(business_contact: business, callee: business.business_name,
                  phone_number_dialed: business.phone_number, start_time: Time.current)
    business.touch(:last_called_at)
    finish(converse)
  rescue Cancelled
    finish("cancelled")
  rescue StandardError => error
    Rails.error.report(error, context: { call_id: @call.id })
    finish("failed", "The call ended because of a technical problem")
  end

  private

  def business_to_call
    [ @request.business, BusinessContact.active.find_by(business_name: @request.provider_name) ]
      .compact.find { |business| business.phone_number.present? }
  end

  def converse
    sequence = 0
    @provider.converse(@call) do |speaker, text|
      raise Cancelled if @request.reload.status == "cancelled"

      LiveTranscript.publish!(call: @call, sequence: sequence += 1, speaker: speaker, text: text)
    end
  end

  def finish(outcome, summary = nil)
    ended_at = Time.current
    @request.with_lock do
      @call.reload
      next if @call.end_time.present?

      @call.update!(outcome_status: outcome, end_time: ended_at, duration: (ended_at - @call.start_time).ceil)
      UsageRecorder.record_call_minutes(@call) unless outcome.in?(UNBILLED_OUTCOMES)
      settle_request(outcome, summary) unless @request.finished?
    end
  end

  def settle_request(outcome, summary)
    if outcome == "connected"
      @request.update!(status: "completed", outcome_summary: "#{@call.callee} confirmed: #{@request.interpreted_task}")
    elsif follow_up_scheduled?
      @request.update!(outcome_summary: "#{outcome.humanize}. The agent will call again.")
    else
      @request.update!(status: "failed", outcome_summary: summary || "#{outcome.humanize}. No more attempts will be made.")
    end
  end

  def follow_up_scheduled?
    follow_up = FollowUp.schedule(@call, RETRY_DELAY.from_now)
    return false unless follow_up.is_a?(FollowUp)

    PlaceDueFollowUpsJob.set(wait_until: follow_up.scheduled_at).perform_later
    true
  end
end
