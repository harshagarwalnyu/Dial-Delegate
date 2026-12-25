class SessionsController < ApplicationController
    # Slows down password guessing; counts every attempt from the same IP.
    rate_limit to: 10, within: 3.minutes, only: :create,
               with: -> { redirect_to new_session_path, alert: "Too many sign-in attempts. Try again in a few minutes." }

    def new
    end

    def create
        email = params[:email].to_s
        password = params[:password].to_s
        # Same time whether or not the email exists, and the normalized lookup uses the unique index.
        user = User.authenticate_by(email: email, password: password) if email.present?

        if email.blank?
            redirect_to new_session_path, alert: "Email can't be blank"
        elsif password.blank?
            redirect_to new_session_path, alert: "Password can't be blank"
        elsif user.nil?
            redirect_to new_session_path, alert: "Invalid email or password"
        elsif user.suspended?
            redirect_to new_session_path, alert: "Your account is suspended"
        else
            reset_session
            session[:user_id] = user.id
            redirect_to root_path
        end
    end

    def destroy
        reset_session
        redirect_to new_session_path
    end
end
