class CallFlagsController < ApplicationController
  before_action :require_login
  before_action :require_staff

  def create
    @call = Call.find(params[:call_review_id])
    @call_flag = @call.call_flags.new(params.require(:call_flag).permit(:category, :note))
    @call_flag.flagged_by = current_user

    if @call_flag.save
      redirect_to call_review_path(@call), notice: "Mistake flagged"
    else
      render "call_reviews/show", status: :unprocessable_content
    end
  end
end
