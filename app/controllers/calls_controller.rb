class CallsController < ApplicationController
  before_action :require_login

  def show
    @call = current_user.call_requests.find(params[:call_request_id]).calls.find(params[:id])
  end
end
