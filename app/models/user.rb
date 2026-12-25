class User < ApplicationRecord
  has_secure_password
  # Call review history is evidence, so it blocks deleting the account (declared first so
  # nothing else is deleted before the check). Resolving a dispute only needs the name cleared.
  has_many :call_disputes, dependent: :restrict_with_error
  has_many :call_flags, foreign_key: :flagged_by_id, inverse_of: :flagged_by, dependent: :restrict_with_error
  has_many :resolved_call_disputes, class_name: "CallDispute", foreign_key: :resolved_by_id,
                                    inverse_of: :resolved_by, dependent: :nullify
  has_many :call_requests, dependent: :destroy
  has_many :integrations, dependent: :destroy
  has_one :subscription, dependent: :destroy
  has_many :usage_records, dependent: :delete_all
  has_one :update_preference, dependent: :destroy
  has_many :user_updates, dependent: :destroy

  ROLES = %w[user employee admin].freeze
  STATUSES = %w[active suspended].freeze
  SEARCHABLE_COLUMNS = %i[first_name last_name email].freeze

  validates :first_name, presence: true
  validates :last_name, presence: true
  # allow_nil: saving other details does not need the password again.
  validates :password, length: { minimum: 8 }, allow_nil: true
  validates :email,
            presence: true,
            uniqueness: { case_sensitive: false },
            format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :role, inclusion: { in: ROLES }
  validates :status, inclusion: { in: STATUSES }
  validate :keeps_an_administrator, on: :update
  before_destroy :keep_last_administrator

  normalizes :email, with: ->(email) { email.strip.downcase }

  scope :admins, -> { where(role: "admin") }
  scope :active_admins, -> { admins.where(status: "active") }

  def self.search(query)
    return all if query.blank?

    pattern = "%#{sanitize_sql_like(query.strip)}%"
    where(SEARCHABLE_COLUMNS.map { |column| arel_table[column].matches(pattern, "\\") }.reduce(:or))
  end

  def admin?
    role == "admin"
  end

  def active_admin?
    admin? && !suspended?
  end

  def suspended?
    status == "suspended"
  end

  def plan
    Plan.find(subscription_tier)
  end

  def pro?
    !plan.free?
  end

  def full_name
    "#{first_name} #{last_name}"
  end

  private

  def keeps_an_administrator
    was_active_admin = role_was == "admin" && status_was == "active"
    return unless was_active_admin && !active_admin?
    return if other_active_admin?

    errors.add(:base, "You cannot remove the last administrator")
  end

  def keep_last_administrator
    return unless active_admin?
    return if other_active_admin?

    errors.add(:base, "You cannot remove the last administrator")
    throw :abort
  end

  # Suspended admins can't sign in, so only active ones keep the app manageable.
  def other_active_admin?
    User.active_admins.where.not(id: id).exists?
  end
end
