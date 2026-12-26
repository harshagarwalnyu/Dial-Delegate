class CallRequestsController < ApplicationController
  PER_PAGE = 25

  before_action :require_login
  before_action :set_call_request, only: %i[show update confirm cancel]
  before_action :load_business_contacts, only: %i[new create]

  def index
    return head :not_found if params[:user_id].present? && params[:user_id].to_i != current_user.id

    matches = current_user.call_requests.search(params[:q])
    @page = [ params[:page].to_i, 1 ].max
    @call_requests = matches.order(:id).limit(PER_PAGE).offset((@page - 1) * PER_PAGE)
    @next_page = matches.count > @page * PER_PAGE
  end

  def new
    @call_request = current_user.call_requests.new
  end

  def create
    @call_request = current_user.call_requests.new(call_request_params)
    # Lock the user so two requests sent at once cannot both pass the limit check.
    saved = current_user.with_lock do
      return render_usage_limit_reached unless usage_limiter.allowed?

      save_and_record_usage
    end

    if saved
      redirect_to @call_request, notice: "Call request created successfully"
    else
      render :new, status: :unprocessable_content
    end
  end

  def show
  end

  def update
    # The agent may only say what the user confirmed.
    if @call_request.confirmed_at? || @call_request.finished?
      return redirect_to @call_request, alert: "This call request can no longer be changed"
    end

    if @call_request.update(call_request_params)
      redirect_to @call_request, notice: "Call request updated successfully"
    else
      render :show, status: :unprocessable_entity
    end
  end

  def confirm
    if @call_request.status == "cancelled"
      return redirect_to call_requests_path, alert: "This call request was cancelled and can't be confirmed"
    end
    if @call_request.call_started? || @call_request.finished?
      return redirect_to @call_request, alert: "The agent has already started on this call request"
    end

    @call_request.assign_attributes(call_request_params) if params.key?(:call_request)
    @call_request.confirmed_at = Time.current
    if @call_request.save(context: :confirmation)
      StartCallJob.perform_later(@call_request)
      redirect_to @call_request, notice: "Call request confirmed successfully"
    else
      render :show, status: :unprocessable_content
    end
  end

  def cancel
    # Locked, so a call that finishes at the same moment keeps its result.
    finished = @call_request.with_lock do
      next true if @call_request.status.in?(%w[completed failed])

      @call_request.update!(status: "cancelled")
      false
    end
    return redirect_to @call_request, alert: "This call request is already finished" if finished

    redirect_to call_requests_path, notice: "Call request cancelled successfully"
  end

  def schedule
    @call_request = current_user.call_requests.find(params[:id])
    return if @call_request.status == "cancelled" || @call_request.scheduled_time.present?
    @calendar_integration = current_user.integrations.find_by(provider: "google_calendar")
    return unless current_user.pro? && CallCalendarScheduling.booking_allowed?(@calendar_integration)
    calendar = Rails.application.config.x.call_scheduling_calendar
    if calendar.nil?
      flash.now[:alert] = "Calendar unavailable. Try again."
      return
    end
    zone = Time.find_zone!("America/New_York")
    date = params[:date].present? ? Date.iso8601(params[:date].to_s) : zone.today
    starts_at = scheduling_slot_start(date, zone)
    return unless starts_at > zone.now
    @available_slot = starts_at if CallCalendarScheduling.slot_available?(calendar, starts_at: starts_at)
  rescue Date::Error
    head :bad_request
  end

  def book_schedule
    call_request = current_user.call_requests.find(params[:id])
    integration = current_user.integrations.find_by(provider: "google_calendar")
    return head :forbidden unless current_user.pro? && CallCalendarScheduling.booking_allowed?(integration)

    zone = Time.find_zone!("America/New_York")
    date = Date.iso8601(params[:date].to_s)
    starts_at = scheduling_slot_start(date, zone)
    return head :bad_request unless params[:starts_at] == starts_at.iso8601 && starts_at > zone.now

    CallCalendarScheduling.book!(
      call_request,
      calendar: Rails.application.config.x.call_scheduling_calendar,
      starts_at: starts_at
    )
    redirect_to call_request_path(call_request), notice: "Call scheduled"
  rescue Date::Error
    head :bad_request
  rescue CallCalendarScheduling::RequestCancelled
    redirect_to schedule_call_request_path(call_request, date: date),
      alert: "This request was cancelled"
  rescue CallCalendarScheduling::AlreadyScheduled
    redirect_to schedule_call_request_path(call_request, date: date),
      alert: "This request is already scheduled"
  rescue CallCalendarScheduling::SlotUnavailable
    redirect_to schedule_call_request_path(call_request, date: date),
      alert: "That time is no longer available"
  rescue CallCalendarScheduling::ProviderUnavailable
    redirect_to schedule_call_request_path(call_request, date: date),
      alert: "Calendar unavailable. Try again."
  end

  private
  def scheduling_slot_start(date, zone)
    zone.local(date.year, date.month, date.day, 15)
  end

  def usage_limiter
    @usage_limiter ||= Subscriptions::UsageLimiter.new(current_user)
  end

  def render_usage_limit_reached
    @call_request.errors.add(:base, usage_limiter.message)
    render :new, status: :unprocessable_content
  end

  def save_and_record_usage
    CallRequest.transaction do
      @call_request.save && UsageRecorder.record_call_request(@call_request)
    end
  end

  def set_call_request
    @call_request = current_user.call_requests.find(params[:id])
  end

  def call_request_params
    params.require(:call_request).permit(
      :task_description,
      :interpreted_task,
      :provider_name,
      :subscription_details,
      :business_id
    )
  end

  def load_business_contacts
    @business_contacts = BusinessContact.active.order(:business_name)
  end
end
