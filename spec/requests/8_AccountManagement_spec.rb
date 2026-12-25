require 'rails_helper'

RSpec.describe 'User Registration and Account Management', type: :request do
    let(:valid_params) do
        {
        user: {
            first_name: 'New',
            last_name: 'Tester',
            email: 'newuser@example.com',
            password: TEST_PASSWORD,
            password_confirmation: TEST_PASSWORD
        }
        }
    end

    let(:existing_user) do
        User.create!(
        first_name: 'Existing',
        last_name: 'User',
        email: 'existing@example.com',
        password: TEST_PASSWORD,
        password_confirmation: TEST_PASSWORD
        )
    end

    describe 'Registration' do
        describe 'GET /users/new' do
            it 'displays the registration form' do
                get '/users/new'
                expect(response).to have_http_status(:success)
            end
        end

        describe 'POST /users' do
            it 'creates an account with valid information' do
                expect {
                post '/users', params: valid_params
                }.to change(User, :count).by(1)
            end

            it 'shows the taken-email error when a duplicate slips past the validation' do
                # Two sign-ups racing: both pass the check, the database index refuses the second.
                allow_any_instance_of(User).to receive(:save).and_raise(ActiveRecord::RecordNotUnique)

                post '/users', params: valid_params

                expect(response).to have_http_status(:unprocessable_entity)
                expect(response.body).to include('Email has already been taken')
            end

            it 'rejects registration with an invalid email' do
                invalid_params = valid_params.deep_dup
                invalid_params[:user][:email] = 'invalid-email'
                expect {
                post '/users', params: invalid_params
                }.not_to change(User, :count)
            end

            it 'rejects registration when required fields are missing' do
                invalid_params = valid_params.deep_dup
                invalid_params[:user][:first_name] = ''

                expect {
                post '/users', params: invalid_params
                }.not_to change(User, :count)
            end

            it 'rejects registration with a blank password' do
                invalid_params = valid_params.deep_dup
                invalid_params[:user][:password] = ''
                invalid_params[:user][:password_confirmation] = ''

                expect {
                    post '/users', params: invalid_params
                }.not_to change(User, :count)

                expect(response).to have_http_status(:unprocessable_entity)
            end

            it 'rejects registration with an existing email address' do
                existing_user

                duplicate_params = valid_params.deep_dup
                duplicate_params[:user][:email] = existing_user.email

                expect {
                post '/users', params: duplicate_params
                }.not_to change(User, :count)
            end

            it 'rejects registration when password confirmation does not match' do
                params = valid_params.deep_dup
                params[:user][:password_confirmation] = 'different'

                expect {
                    post '/users', params: params
                }.not_to change(User, :count)

                expect(response).to have_http_status(:unprocessable_entity)
                expect(Nokogiri::HTML(response.body).text).to include("doesn't match Password")
            end
        end
    end

    describe 'Sign in' do
        describe 'GET /session/new' do
            it 'displays the sign-in form' do
                get '/session/new'

                expect(response).to have_http_status(:success)
            end
        end

        describe 'POST /session' do
            it 'authenticates a user with correct credentials' do
                user = existing_user

                post '/session', params: {
                email: user.email,
                password: TEST_PASSWORD
                }

                expect(response).to redirect_to(root_path)
                expect(session[:user_id]).to eq(user.id)
            end

            it 'signs in with the email typed in capitals and with spaces around it' do
                user = existing_user

                post '/session', params: { email: "  #{user.email.upcase} ", password: TEST_PASSWORD }

                expect(session[:user_id]).to eq(user.id)
            end

            it 'rejects incorrect credentials' do
                user = existing_user

                post '/session', params: {
                email: user.email,
                password: 'WrongPassword123!'
                }

                expect(response).to redirect_to(new_session_path)
                expect(flash[:alert]).to eq('Invalid email or password')
                expect(session[:user_id]).to be_nil
            end

            it 'rejects empty credentials' do
                post '/session', params: {
                email: '',
                password: ''
                }

                expect(response).to redirect_to(new_session_path)
                expect(flash[:alert]).to eq('Email can\'t be blank')
                expect(session[:user_id]).to be_nil
            end

            it 'allows an authenticated user to access the application' do
                user = existing_user

                post '/session', params: {
                email: user.email,
                password: TEST_PASSWORD
                }

                follow_redirect! if response.redirect?

                expect(response).to have_http_status(:success)
            end
        end

        describe 'DELETE /session' do
            it 'clears the session when the user signs out' do
                user = existing_user

                post '/session', params: {
                    email: user.email,
                    password: TEST_PASSWORD
                }

                delete '/session'

                expect(response).to redirect_to(new_session_path)

                get '/account/edit'

                expect(response).to redirect_to(new_session_path)
            end
        end
    end

    describe 'Account management' do
        describe 'GET /account/edit' do
            it 'requires authentication' do
                get '/account/edit'

                expect(response).to redirect_to(new_session_path)
                expect(flash[:alert]).to eq('Please sign in')
                expect(session[:user_id]).to be_nil
            end

            it 'allows an authenticated user to access their profile' do
                user = existing_user

                post '/session', params: {
                email: user.email,
                password: TEST_PASSWORD
                }

                get '/account/edit'

                expect(response).to have_http_status(:success)
            end
        end

        describe 'PATCH /account' do
            it 'requires authentication to update an account' do
                user = existing_user

                patch '/account', params: {
                    user: {
                        email: 'changed@example.com'
                    }
                }

                expect(response).to redirect_to(new_session_path)
                expect(user.reload.email).to eq('existing@example.com')
            end

            it 'updates account information with valid details' do
                user = existing_user

                post '/session', params: {
                email: user.email,
                password: TEST_PASSWORD
                }

                patch '/account', params: {
                user: {
                    email: 'updated@example.com'
                }
                }

                expect(user.reload.email).to eq('updated@example.com')
            end

            it 'rejects invalid account information' do
                user = existing_user

                post '/session', params: {
                email: user.email,
                password: TEST_PASSWORD
                }

                patch '/account', params: {
                user: {
                    email: 'invalid-email'
                }
                }

                expect(user.reload.email).to eq('existing@example.com')
            end

            it 'preserves existing information when no changes are submitted' do
                user = existing_user

                post '/session', params: {
                email: user.email,
                password: TEST_PASSWORD
                }

                original_email = user.email

                patch '/account', params: {
                user: {
                    email: original_email
                }
                }

                expect(user.reload.email).to eq(original_email)
            end

            it 'does not allow users to update another users account' do
                user_a = existing_user

                user_b = User.create!(
                    first_name: 'Another',
                    last_name: 'User',
                    email: 'another@example.com',
                    password: TEST_PASSWORD,
                    password_confirmation: TEST_PASSWORD
                )

                post '/session', params: {
                    email: user_a.email,
                    password: TEST_PASSWORD
                }

                patch '/account', params: {
                    user: {
                        id: user_b.id,
                        email: 'hacked@example.com'
                    }
                }

                expect(user_a.reload.email).to eq('hacked@example.com')
                expect(user_b.reload.email).to eq('another@example.com')
            end
            it 'displays a confirmation after updating account information' do
                user = existing_user

                post '/session', params: {
                    email: user.email,
                    password: TEST_PASSWORD
                }

                patch '/account', params: {
                    user: {
                        email: 'updated@example.com'
                    }
                }

                follow_redirect!

                expect(response.body).to include('Account updated.')
            end
        end
    end
end
