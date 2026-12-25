class ServiceFinderController < ApplicationController
  before_action :require_login

  def index
    @company = params[:company].to_s
    @location = params[:location].to_s
    @call_request = if params[:call_request_id].present?
                      current_user.call_requests.find_by(id: params[:call_request_id])
    else
                      current_user.call_requests
                      .where(confirmed_at: nil)
                      .where.not(status: "cancelled")
                      .order(created_at: :desc)
                      .first
    end
    @businesses = []
    @search_error = nil
    @selection_error = nil
    @no_results = false

    return unless params.key?(:company)

    if @company.blank?
      @search_error = "Company or service is required"
      return
    end

    @businesses = BusinessContact.search(@company, @location)
    @no_results = @businesses.empty?
  end

  def select
    @call_request = find_open_call_request
    return unless @call_request


    @company = params[:company].to_s
    @location = params[:location].to_s
    @businesses = BusinessContact.search(@company, @location)
    @no_results = @businesses.empty?
    @business = BusinessContact.find_by(id: params[:business_id])

    unless @business
        @selection_error = "Business not found."
        return render :index, status: :unprocessable_entity
    end

    if @business.phone_number.blank?
      @selection_error = "Phone number unavailable"
      return render :index, status: :unprocessable_entity
    end

    @call_request.update!(business: @business)

    redirect_to service_finder_path(
      company: @company,
      location: @location,
      call_request_id: @call_request.id
    ), notice: "Business selected."
  end

  def confirm
    @call_request = find_open_call_request
    return unless @call_request

    unless @call_request.business&.phone_number.present?
      @company = params[:company].to_s
      @location = params[:location].to_s
      @businesses = BusinessContact.search(@company, @location)
      @no_results = @businesses.empty?
      @selection_error = "Phone number unavailable or invalid."
      return render :index, status: :unprocessable_entity
    end
    redirect_to call_request_path(@call_request), notice: "Business selected. Please review and confirm your request."
  end

  def cancel
    @call_request = find_open_call_request
    return unless @call_request

    @call_request.update!(business: nil)

    redirect_to service_finder_path(call_request_id: @call_request.id), notice: "Selection cancelled."
  end


private

  def find_open_call_request
    call_request = current_user.call_requests.find_by(
      id: params[:call_request_id]
    )

    unless call_request
      redirect_to service_finder_path, alert: "Call request not found."
      return nil
    end

    if call_request.confirmed_at.present? || call_request.status == "cancelled"
      redirect_to service_finder_path,
                  alert: "This call request can no longer be modified."
      return nil
    end

    call_request
  end
end
