module Staff
  # The shared business directory is managed by employees and platform
  # administrators only (spec 2.2). Users read it through feature 0 and 1.
  class BusinessContactPolicy < ApplicationPolicy
    STAFF_ROLES = %w[employee admin].freeze

    def index? = staff?
    def create? = staff?
    def update? = staff?
    def destroy? = staff?

    private

    def staff?
      STAFF_ROLES.include?(user&.role)
    end
  end
end
