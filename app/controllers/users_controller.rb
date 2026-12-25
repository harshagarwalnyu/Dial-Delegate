class UsersController < ApplicationController
    def new
        @user = User.new
    end

    def create
        @user = User.new(user_params)

        if @user.save
            reset_session
            session[:user_id] = @user.id
            redirect_to root_path, notice: "Welcome! You have successfully signed up."
        else
            render :new, status: :unprocessable_entity
        end
    rescue ActiveRecord::RecordNotUnique
        # Two sign-ups raced past the uniqueness check; the database index refused the second.
        @user.errors.add(:email, :taken)
        render :new, status: :unprocessable_entity
    end

    def home
    end

    private

    def user_params
        params.require(:user).permit(
        :first_name,
        :last_name,
        :email,
        :password,
        :password_confirmation
        )
    end
end
