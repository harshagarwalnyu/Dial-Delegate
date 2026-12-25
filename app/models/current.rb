# Per-request details the audit log needs (spec 2.8), set by
# ApplicationController and reset automatically after each request.
class Current < ActiveSupport::CurrentAttributes
  attribute :user, :ip_address, :user_agent
end
