class Call < ApplicationRecord
  # Optional: Call Quality Review (feature 13) creates calls that aren't tied to a call request.
  belongs_to :call_request, optional: true
  belongs_to :business_contact, optional: true
  has_many :call_flags, dependent: :destroy
  has_one :call_dispute, dependent: :destroy

  # Calls staff should look at: the call failed, or the user has an open dispute about it.
  scope :needs_review, -> {
    failed = arel_table[:outcome_status].eq("failed")
    disputed = CallDispute.arel_table[:status].eq("open")
    left_joins(:call_dispute).where(failed.or(disputed))
  }
  after_save_commit :enqueue_call_update
  after_update :save_final_transcript, if: :saved_change_to_end_time?

  def update_alert_outcome
    case outcome_status
    when "completed", "connected"
      "completed"
    when "failed", *FollowUp::FAILED_OUTCOMES
      "failed"
    end
  end

  private

  def enqueue_call_update
    return unless end_time.present? && call_request_id.present? && update_alert_outcome
    return unless saved_change_to_end_time? || saved_change_to_outcome_status?

    PublishCallUpdateJob.perform_later(id)
  end

  def save_final_transcript
    return unless end_time.present?

    saved_transcript = Transcript.find_by(call_id: id)
    return if saved_transcript.blank? || saved_transcript.timestamped_segments.empty?

    full_text = saved_transcript.formatted_text
    saved_transcript.update!(full_text: full_text)
    update_columns(transcript: full_text)
  end
end
