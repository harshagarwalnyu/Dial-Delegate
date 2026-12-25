module Staff
  # Base for pages under /staff. Every action needs a signed-in user, and
  # records are authorized with the Staff:: policies.
  class BaseController < ApplicationController
    before_action :require_login

    private

    def authorize_staff(record)
      authorize [ :staff, record ]
    end
  end
end
