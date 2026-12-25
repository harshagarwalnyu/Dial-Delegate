# Append-only record of who changed what and when (spec 2.8).
class AuditLog < ApplicationRecord
  ACTIONS = %w[create update destroy].freeze

  validates :action, inclusion: { in: ACTIONS }
  validates :auditable_type, :auditable_id, presence: true

  def readonly?
    persisted? || super
  end
end
