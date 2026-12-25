require 'rails_helper'

RSpec.describe BusinessContact, type: :model do
  describe '.search' do
    before do
      BusinessContact.create!(
        business_name: 'Netflix',
        category: 'Netflix support',
        location: 'New York, NY',
        phone_number: '18005854200'
      )

      BusinessContact.create!(
        business_name: 'Netflix Customer Support',
        category: 'Streaming services',
        location: 'New York, NY',
        phone_number: '18005854201'
      )

      BusinessContact.create!(
        business_name: 'Netflix',
        category: 'Streaming services',
        location: 'Brooklyn, NY',
        phone_number: '18005854202'
      )
    end

    it 'finds businesses matching the company or service description' do
      results = BusinessContact.search('Netflix support', 'New York, NY')

      expect(results.map(&:business_name))
        .to include('Netflix', 'Netflix Customer Support')
    end

    it 'matches businesses case-insensitively' do
      results = BusinessContact.search('NETFLIX', 'New York, NY')

      expect(results).not_to be_empty
    end

    it 'filters businesses by location' do
      results = BusinessContact.search('Netflix', 'Brooklyn')

      expect(results.count).to eq(1)
      expect(results.first.location).to eq('Brooklyn, NY')
    end

    it 'returns an empty collection when no businesses match' do
      results = BusinessContact.search('Netflix', 'Burano, Italy')

      expect(results).to be_empty
    end
  end
end


RSpec.describe CallRequest, type: :model do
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
      location: 'New York, NY',
      phone_number: '18005854200',
      category: 'Streaming services'
    )
  end

  let(:second_business) do
    BusinessContact.create!(
      business_name: 'Hulu',
      location: 'New York, NY',
      phone_number: '18004854854',
      category: 'Streaming services'
    )
  end

  let(:call_request) do
    CallRequest.create!(
      user: user,
      task_description: 'Cancel my streaming subscription'
    )
  end

  describe 'business association' do
    it 'associates a call request with a selected business' do
      call_request.update!(business: business)

      expect(call_request.reload.business).to eq(business)
    end

    it 'allows changing the selected business' do
      call_request.update!(business: business)
      call_request.update!(business: second_business)

      expect(call_request.reload.business).to eq(second_business)
    end

    it 'allows a call request without a selected business' do
      expect(call_request.business).to be_nil
    end
  end
end
