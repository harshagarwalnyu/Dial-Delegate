module Admin
  class UsersController < ApplicationController
    before_action :require_login
    before_action :require_admin
    before_action :set_user, only: %i[show update suspend reactivate destroy]
    before_action :refuse_self, only: %i[suspend destroy]

    PER_PAGE = 25

    def index
      @page = [ params[:page].to_i, 1 ].max
      # One extra row tells us whether there is a next page without a second count query.
      users = User.search(params[:q]).order(:last_name, :first_name, :id)
                  .limit(PER_PAGE + 1).offset((@page - 1) * PER_PAGE).to_a
      @next_page = users.size > PER_PAGE
      @users = users.first(PER_PAGE)
    end

    def show
    end

    def update
      if @user.update(role: params.require(:user)[:role])
        redirect_to admin_user_path(@user), notice: "Role updated"
      else
        # Keep the errors but show the role that is actually saved.
        @user.restore_attributes([ :role ])
        render :show, status: :unprocessable_entity
      end
    end

    def suspend
      @user.update!(status: "suspended")
      redirect_to admin_user_path(@user), notice: "Account suspended"
    end

    def reactivate
      @user.update!(status: "active")
      redirect_to admin_user_path(@user), notice: "Account reactivated"
    end

    def destroy
      if params[:confirm_email].to_s.strip.casecmp?(@user.email)
        if @user.destroy
          redirect_to admin_users_path, notice: "Account deleted"
        else
          # Self-deletion and the last admin are refused earlier, so this is call review history.
          redirect_to admin_user_path(@user), alert: "This account has call review history. Suspend it instead."
        end
      else
        redirect_to admin_user_path(@user), alert: "Confirmation does not match"
      end
    end

    private

    def refuse_self
      return unless @user == current_user

      redirect_to admin_user_path(@user), alert: "You cannot suspend or delete your own account"
    end

    def set_user
      @user = User.find(params[:id])
    end

    def require_admin
      return if current_user.admin?

      redirect_to root_path, alert: "You are not authorized to view that page"
    end
  end
end
