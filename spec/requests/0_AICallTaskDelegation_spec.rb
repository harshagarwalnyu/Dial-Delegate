require 'rails_helper'

RSpec.describe 'AI Call Task Delegation', type: :request do
    let(:password) { 'Password123!' }

    let(:user) do
        User.create!(
        first_name: 'Test',
        last_name: 'User',
        email: 'test@example.com',
        password: password
        )
    end

    let(:provider) do
        BusinessContact.create!(
        business_name: 'Example Provider',
        phone_number: '18005550100',
        category: 'Subscriptions'
        )
    end

    let(:valid_details) do
        {
        interpreted_task: 'Cancel the subscription',
        provider_name: 'Example Provider',
        subscription_details: 'Premium subscription'
        }
    end

    before do
        post session_path, params: {
        email: user.email,
        password: password
        }
    end

    # ============================================================
    # USER STORY 1: Describe a task in plain language
    # ============================================================

    describe 'creating a call request' do
        it 'creates a request with the submitted task description' do
        description = 'Call the provider and cancel my Premium subscription'

        expect {
            post call_requests_path, params: {
            call_request: { task_description: description }
            }
        }.to change(CallRequest, :count).by(1)

        request = CallRequest.last

        expect(request.user).to eq(user)
        expect(request.task_description).to eq(description)
        expect(response).to redirect_to(call_request_path(request))
        end

        it 'preserves dates, subscription details, confirmation numbers, and special characters' do
        description = "Cancel my Premium subscription before December 15.\nConfirmation: ABC123 – €"

        post call_requests_path, params: {
            call_request: { task_description: description }
        }

        expect(CallRequest.last.task_description).to eq(description)
        end

        it 'rejects an empty task description' do
        expect {
            post call_requests_path, params: {
            call_request: { task_description: '' }
            }
        }.not_to change(CallRequest, :count)

        expect(response).to have_http_status(:unprocessable_entity)
        expect(response.body).to match(/description|required|blank/i)
        end

        it 'rejects a whitespace-only task description' do
        expect {
            post call_requests_path, params: {
            call_request: { task_description: '   ' }
            }
        }.not_to change(CallRequest, :count)

        expect(response).to have_http_status(:unprocessable_entity)
        end
    end

    # ============================================================
    # USER STORY 2: Review and confirm call details
    # ============================================================

    describe 'reviewing a call request' do
        let!(:call_request) do
        CallRequest.create!(
            user: user,
            task_description: 'Cancel my subscription',
            **valid_details
        )
        end

        it 'displays the AI-prepared call details without starting a call' do
        get call_request_path(call_request)

        expect(response).to have_http_status(:ok)
        expect(response.body).to include('Cancel the subscription')
        expect(response.body).to include('Example Provider')
        expect(response.body).to include('Premium subscription')
        expect(call_request.reload.call_started).to be(false)
        end

        it 'saves corrected call details' do
        updated_details = {
            interpreted_task: 'Cancel the correct subscription',
            subscription_details: 'Updated Premium subscription'
        }

        patch call_request_path(call_request), params: {
            call_request: updated_details
        }

        call_request.reload

        expect(call_request.interpreted_task)
            .to eq('Cancel the correct subscription')

        expect(call_request.subscription_details)
            .to eq('Updated Premium subscription')
        end

        it 'rejects confirmation when prepared details are incomplete' do
        call_request.update_column(:interpreted_task, '')

        patch confirm_call_request_path(call_request)

        expect(response).to have_http_status(:unprocessable_entity)
        expect(response.body).to match(/required|invalid|missing/i)
        expect(call_request.reload.call_started).to be(false)
        end

        it 'confirms a request with complete prepared details without assuming a call has started' do
        patch confirm_call_request_path(call_request)
        call_request.reload
        expect(response).to have_http_status(:redirect)
        expect(call_request.confirmed_at).not_to be_nil
        expect(call_request.call_started).to be(false)
        end

        it 'allows the user to cancel without starting a call' do
        patch cancel_call_request_path(call_request)

        call_request.reload

        expect(response).to have_http_status(:redirect)
        expect(call_request.status).to eq('cancelled')
        expect(call_request.call_started).to be(false)
        end
    end

    # ============================================================
    # USER STORY 3: Select a target for the call
    # ============================================================

    describe 'selecting a provider' do
        it 'associates a new request with the selected provider' do
        selected_provider = provider

        post call_requests_path, params: {
            call_request: {
            task_description: 'Cancel my subscription',
            business_id: selected_provider.id
            }
        }

        expect(CallRequest.last.business).to eq(selected_provider)
        end

        it 'displays the selected provider name and phone number' do
        get business_contact_path(provider)

        expect(response).to have_http_status(:ok)
        expect(response.body).to include(provider.business_name)
        expect(response.body).to include(provider.phone_number)
        end

        it "displays a message when no eligible provider is available" do
        BusinessContact.delete_all

        get business_contacts_path

        expect(response).to have_http_status(:ok)
        expect(response.body).to match(/no eligible provider/i)
        end

        it 'associates the request with the exact provider when names are duplicated' do
        first_provider = BusinessContact.create!(
            business_name: 'Example Provider',
            phone_number: '18005550101',
            category: 'Subscriptions'
        )

        second_provider = BusinessContact.create!(
            business_name: 'Example Provider',
            phone_number: '18005550102',
            category: 'Subscriptions'
        )

        post call_requests_path, params: {
            call_request: {
            task_description: 'Cancel my subscription',
            business_id: second_provider.id
            }
        }

        expect(CallRequest.last.business).to eq(second_provider)
        expect(CallRequest.last.business).not_to eq(first_provider)
        end
    end
end
