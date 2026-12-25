class UsageController < ApplicationController
  before_action :require_login

  def show
    @summary = UsageSummary.new(current_user)
  end
end
