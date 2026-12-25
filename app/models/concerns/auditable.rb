# Writes an AuditLog row whenever a record is created, updated or destroyed,
# with the signed-in user and request details from Current.
module Auditable
  extend ActiveSupport::Concern

  IGNORED_ATTRIBUTES = %w[created_at updated_at].freeze

  included do
    after_create { write_audit_log("create", saved_changes) }
    after_update { write_audit_log("update", saved_changes) }
    after_destroy { write_audit_log("destroy", attributes.transform_values { |value| [ value, nil ] }) }
  end

  private

  def write_audit_log(action, changes)
    changes = changes.except(*IGNORED_ATTRIBUTES)
    return if changes.empty?

    AuditLog.create!(
      actor_id: Current.user&.id,
      actor_role: Current.user&.role,
      action: action,
      auditable_type: self.class.name,
      auditable_id: id,
      audited_changes: changes,
      ip_address: Current.ip_address,
      user_agent: Current.user_agent
    )
  end
end
