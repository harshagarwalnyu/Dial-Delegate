class CallRequest < ApplicationRecord
  STATUSES = %w[pending in_progress completed cancelled failed].freeze
  FINISHED_STATUSES = %w[completed failed cancelled].freeze
  MAX_ATTEMPTS = 3

  belongs_to :user
  belongs_to :business,
             class_name: "BusinessContact",
             foreign_key: :business_id,
             optional: true
  has_many :calls, -> { order(:start_time) }, dependent: :nullify
  has_many :follow_ups, dependent: :destroy

  scope :search, ->(keyword) {
    return all if keyword.blank?

    # sanitize_sql_like escapes % and _ with a backslash; SQLite only honours it with ESCAPE.
    pattern = "%#{sanitize_sql_like(keyword)}%"
    left_joins(:calls)
      .where("call_requests.task_description LIKE :pattern ESCAPE '\\' OR calls.transcript LIKE :pattern ESCAPE '\\'",
             pattern: pattern)
      .distinct
  }

  validates :task_description, presence: true
  # optional: true skips Rails' existence check, so check it when an id was given.
  validates :business, presence: { message: "must exist" }, if: :business_id?
  validate :business_must_be_active, if: :will_save_change_to_business_id?
  validates :status, inclusion: { in: STATUSES }

  validates :interpreted_task, presence: { message: "is required" }, on: :confirmation
  validates :provider_name, presence: { message: "is required" }, on: :confirmation
  validates :subscription_details, presence: { message: "is required" }, on: :confirmation

  def status_label
    status.humanize
  end

  def finished?
    status.in?(FINISHED_STATUSES)
  end

  def out_of_attempts?
    calls.count >= MAX_ATTEMPTS
  end

  private

  def business_must_be_active
    errors.add(:business, "is no longer available") if business&.archived?
  end
end
