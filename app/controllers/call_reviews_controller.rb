class CallReviewsController < ApplicationController
  before_action :require_login
  before_action :require_staff

  PER_PAGE = 25

  def index
    @page = [ params[:page].to_i, 1 ].max
    # One extra row tells us whether there is a next page without a second count query.
    calls = Call.needs_review.includes(:business_contact, :call_dispute).order(created_at: :desc, id: :desc)
                .limit(PER_PAGE + 1).offset((@page - 1) * PER_PAGE).to_a
    @next_page = calls.size > PER_PAGE
    @calls = calls.first(PER_PAGE)
  end

  def show
    @call = Call.find(params[:id])
    @call_flag = @call.call_flags.new
  end
end
