class CallDisputesController < ApplicationController
  before_action :require_login
  before_action :require_staff

  def update
    @call = Call.find(params[:call_review_id])
    dispute = @call.call_dispute or raise ActiveRecord::RecordNotFound
    if dispute.status == "resolved"
      return redirect_to call_review_path(@call), alert: "This dispute was already resolved"
    end

    attrs = params.require(:call_dispute)
    # The version the form was rendered with; a newer one in the DB makes the save raise.
    # require answers 400 when it is missing, instead of saving without the check.
    dispute.lock_version = attrs.require(:lock_version)

    if dispute.resolve(by: current_user, note: attrs[:resolution_note])
      redirect_to call_review_path(@call), notice: "Dispute resolved"
    else
      @call_flag = @call.call_flags.new
      render "call_reviews/show", status: :unprocessable_content
    end
  rescue ActiveRecord::StaleObjectError
    redirect_to call_review_path(@call), alert: "Someone else changed this dispute. Reload the page and try again."
  end
end
