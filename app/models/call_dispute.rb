class CallDispute < ApplicationRecord
  STATUSES = %w[open resolved].freeze

  belongs_to :call
  belongs_to :user
  belongs_to :resolved_by, class_name: "User", optional: true

  validates :reason, presence: true
  validates :status, inclusion: { in: STATUSES }
  validates :resolution_note, presence: true, if: -> { status == "resolved" }

  # Saves with the lock_version this copy was loaded with, so a copy loaded
  # before someone else resolved the dispute raises ActiveRecord::StaleObjectError.
  def resolve(by:, note:)
    assign_attributes(status: "resolved", resolution_note: note, resolved_by: by, resolved_at: Time.current)
    save
  end
end
