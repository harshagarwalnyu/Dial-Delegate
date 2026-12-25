require 'rails_helper'

RSpec.describe 'Service Finder', type: :request do
  let(:user) do
    User.create!(
      first_name: 'Test',
      last_name: 'User',
      email: 'test@example.com',
      password: TEST_PASSWORD
    )
  end

  let(:business) do
    BusinessContact.create!(
      business_name: 'Netflix',
      category: 'Streaming services',
      location: 'New York, NY',
      phone_number: '18005854200'
    )
  end

  let(:second_business) do
    BusinessContact.create!(
      business_name: 'Hulu',
      category: 'Streaming services',
      location: 'New York, NY',
      phone_number: '18004854854'
    )
  end

  let(:call_request) do
    CallRequest.create!(
      user: user,
      task_description: 'Cancel my Netflix subscription'
    )
  end

  before do
    post '/session', params: {
      email: user.email,
      password: TEST_PASSWORD
    }
  end

  describe 'GET /service_finder' do
    it 'displays the service finder' do
      get '/service_finder'

      expect(response).to have_http_status(:success)
      expect(response.body).to include('Company or service')
      expect(response.body).to include('Location')
    end

    it 'defaults to the newest open call request' do
      call_request
      newer_request = user.call_requests.create!(
          task_description: 'Change my subscription'
      )

      get '/service_finder'

      expect(response).to have_http_status(:success)
      assert_select 'input[name="call_request_id"][value=?]', newer_request.id.to_s
    end

    it 'uses the specified call request when an ID is provided' do
      older_request = call_request
      user.call_requests.create!(
          task_description: 'Change my subscription'
      )

      get '/service_finder', params: {
          call_request_id: older_request.id
      }

      expect(response).to have_http_status(:success)
      assert_select 'input[name="call_request_id"][value=?]', older_request.id.to_s
    end

    it 'does not select another user’s call request' do
      other_user = User.create!(
          first_name: 'Other',
          last_name: 'User',
          email: 'other@example.com',
          password: TEST_PASSWORD
      )

      other_request = other_user.call_requests.create!(
          task_description: 'Cancel subscription'
      )

      get '/service_finder', params: {
          call_request_id: other_request.id
      }

      expect(response).to have_http_status(:success)
      expect(response.body).not_to include(
          "name=\"call_request_id\" value=\"#{other_request.id}\""
      )
  end

  it 'does not default to confirmed or cancelled requests' do
    confirmed_request = call_request
    confirmed_request.update!(confirmed_at: Time.current)

    cancelled_request = user.call_requests.create!(
        task_description: 'Cancel subscription',
        status: 'cancelled'
    )

    get '/service_finder'

    expect(response).to have_http_status(:success)
    expect(response.body).not_to include(
        "name=\"call_request_id\" value=\"#{confirmed_request.id}\""
    )
    expect(response.body).not_to include(
        "name=\"call_request_id\" value=\"#{cancelled_request.id}\""
    )
  end

    it 'returns matching businesses' do
      business

      get '/service_finder', params: {
        company: 'Netflix',
        location: 'New York, NY'
      }

      expect(response).to have_http_status(:success)
      expect(response.body).to include('Netflix')
      expect(response.body).to include('18005854200')
    end

    it 'rejects searches without a company or service description' do
      get '/service_finder', params: {
        company: '',
        location: 'New York, NY'
      }

      expect(response).to have_http_status(:success)
      expect(response.body).to match(/company or service.*required|required/i)
      expect(response.body).not_to include('business-result')
    end

    it 'displays a message when no businesses match' do
      get '/service_finder', params: {
        company: 'Netflix',
        location: 'Burano, Italy'
      }

      expect(response).to have_http_status(:success)
      expect(response.body).to match(/no matching businesses found|no results/i)
    end

    it 'preserves the search parameters when no results are found' do
      get '/service_finder', params: {
        company: 'Netflix',
        location: 'Burano, Italy'
      }

      expect(response).to have_http_status(:success)
      expect(response.body).to include('value="Netflix"')
      expect(response.body).to include('value="Burano, Italy"')
    end

    it 'displays distinguishing information for similar businesses' do
      business
      second_business

      get '/service_finder', params: {
        company: 'Streaming services',
        location: 'New York, NY'
      }

      expect(response.body).to include('Netflix')
      expect(response.body).to include('Hulu')
      expect(response.body).to include('18005854200')
      expect(response.body).to include('18004854854')
    end

    it 'identifies businesses without available phone numbers' do
      # Saved without validation: a business added before the directory required a phone number (feature 12).
      unavailable_business = BusinessContact.new(
        business_name: 'Netflix',
        category: 'Streaming services',
        location: 'New York, NY',
        phone_number: nil
      ).tap { |business| business.save!(validate: false) }

      get '/service_finder', params: {
        company: 'Netflix',
        location: 'New York, NY'
      }

      expect(response.body).to include(unavailable_business.business_name)
      expect(response.body).to match(/phone number unavailable|no phone number/i)
    end
  end

  describe 'POST /service_finder/select' do
  it 'allows selecting an individual business' do
    business
    call_request

    post '/service_finder/select', params: {
      business_id: business.id,
      call_request_id: call_request.id
    }

    expect(response).to redirect_to(service_finder_path(company: "", location: "", call_request_id: call_request.id))
    expect(call_request.reload.business).to eq(business)
    expect(call_request.reload.confirmed_at).to be_nil
  end

  it 'does not allow selecting a business without a phone number' do
    # Saved without validation: a business added before the directory required a phone number (feature 12).
    unavailable_business = BusinessContact.new(
      business_name: 'Netflix',
      location: 'New York, NY',
      phone_number: nil
    ).tap { |business| business.save!(validate: false) }

    call_request

    post '/service_finder/select', params: {
      business_id: unavailable_business.id,
      call_request_id: call_request.id
    }

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.body).to match(/phone number unavailable/i)
    expect(call_request.reload.business).to be_nil
  end

  it 'does not modify an already confirmed request' do
    call_request.update!(confirmed_at: Time.current)

    post '/service_finder/select', params: {
      business_id: business.id,
      call_request_id: call_request.id
    }

    expect(response).to redirect_to(service_finder_path)
    expect(call_request.reload.business).to be_nil
  end

  it 'does not modify a cancelled request' do
    call_request.update!(status: 'cancelled')

    post '/service_finder/select', params: {
      business_id: business.id,
      call_request_id: call_request.id
    }

    expect(response).to redirect_to(service_finder_path)
    expect(call_request.reload.business).to be_nil
  end

  it 'does not modify another user’s request' do
    other_user = User.create!(
      first_name: 'Other',
      last_name: 'User',
      email: 'other@example.com',
      password: TEST_PASSWORD
    )

    other_request = CallRequest.create!(
      user: other_user,
      task_description: 'Cancel subscription'
    )

    post '/service_finder/select', params: {
      business_id: business.id,
      call_request_id: other_request.id
    }

    expect(response).to redirect_to(service_finder_path)
    expect(other_request.reload.business).to be_nil
  end

  it 'handles a missing call request' do
    post '/service_finder/select', params: {
      business_id: business.id,
      call_request_id: 999999
    }

    expect(response).to redirect_to(service_finder_path)
    expect(flash[:alert]).to be_present
  end
end

  describe 'PATCH /service_finder/confirm' do
    it 'redirects to the call request page without confirming the request' do
    business
    call_request.update!(business: business)

    patch '/service_finder/confirm', params: {
      call_request_id: call_request.id
    }

    expect(response).to redirect_to(call_request_path(call_request))
    expect(call_request.reload.business).to eq(business)
    expect(call_request.reload.confirmed_at).to be_nil
  end
  it 'does not proceed when the selected business has no phone number' do
    # Saved without validation: a business added before the directory required a phone number (feature 12).
    unavailable_business = BusinessContact.new(
      business_name: 'Netflix',
      location: 'New York, NY',
      phone_number: nil
    ).tap { |business| business.save!(validate: false) }
    call_request.update!(business: unavailable_business)

    patch '/service_finder/confirm', params: {
      call_request_id: call_request.id
    }

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.body).to match(/phone number unavailable or invalid/i)
    expect(call_request.reload.confirmed_at).to be_nil
  end
   it 'does not confirm an already cancelled request' do
    call_request.update!(status: 'cancelled')

    patch '/service_finder/confirm', params: {
      call_request_id: call_request.id
    }

    expect(response).to redirect_to(service_finder_path)
    expect(call_request.reload.confirmed_at).to be_nil
    end
  end

  describe 'PATCH /service_finder/cancel' do
  it 'cancels the business selection for the specified request' do
    business
    call_request.update!(business: business)

    patch '/service_finder/cancel', params: {
      call_request_id: call_request.id
    }

    expect(response).to redirect_to(service_finder_path(call_request_id: call_request.id))
    expect(call_request.reload.business).to be_nil
  end

  it 'does not modify an already confirmed request' do
    call_request.update!(
      business: business,
      confirmed_at: Time.current
    )

    patch '/service_finder/cancel', params: {
      call_request_id: call_request.id
    }

    expect(response).to redirect_to(service_finder_path)
    expect(call_request.reload.business).to eq(business)
  end

  it 'does not modify another user’s request' do
    other_user = User.create!(
      first_name: 'Other',
      last_name: 'User',
      email: 'other@example.com',
      password: TEST_PASSWORD
    )

    other_request = CallRequest.create!(
      user: other_user,
      task_description: 'Cancel subscription',
      business: business
    )

    patch '/service_finder/cancel', params: {
      call_request_id: other_request.id
    }

    expect(response).to redirect_to(service_finder_path)
    expect(other_request.reload.business).to eq(business)
  end
end
end
