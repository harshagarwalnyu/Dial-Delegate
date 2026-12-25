class FollowUp < ApplicationRecord
  STATUSES = %w[scheduled placed cancelled].freeze
  FAILED_OUTCOMES = %w[no_answer voicemail].freeze

  belongs_to :call_request
  belongs_to :call

  validates :scheduled_at, presence: true
  validates :status, inclusion: { in: STATUSES }
  validates :call_id, uniqueness: true

  scope :due, ->(now) { where(status: "scheduled", scheduled_at: ..now) }

  def self.schedule(call, scheduled_at)
    call_request = call.call_request
    return unless call_request
    return if call_request.user.subscription_tier != "pro"
    return unless FAILED_OUTCOMES.include?(call.outcome_status)
    return if call_request.finished?
    return if exists?(call: call)
    return call_request.update!(status: "failed") if call_request.out_of_attempts?

    create!(call_request: call_request, call: call, scheduled_at: scheduled_at, status: "scheduled")
  rescue ActiveRecord::RecordNotUnique
    # Another run scheduled this attempt's follow-up first.
    nil
  end

  def self.place_due(now)
    due(now).find_each do |follow_up|
      if follow_up.call_request.finished?
        follow_up.update!(status: "cancelled")
        next
      end

      # Claim the follow-up first so an overlapping run can't place it too.
      claimed = where(id: follow_up.id, status: "scheduled").update_all(status: "placed", updated_at: now)
      next unless claimed == 1

      call = follow_up.call_request.calls.create!(start_time: now)
      RunCallJob.perform_later(call)
    end
  end
end
