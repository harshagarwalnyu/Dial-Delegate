require 'rails_helper'

RSpec.describe CallRequest, type: :model do
    let(:user) do
        User.create!(
        first_name: 'Test',
        last_name: 'User',
        email: 'test@example.com',
        password: 'Password123!'
        )
    end

    let(:provider) do
        BusinessContact.create!(
        business_name: 'Example Provider',
        phone_number: '18005550100',
        category: 'Subscriptions'
        )
    end

    let(:request) do
        described_class.new(
        user: user,
        task_description: 'Cancel my subscription'
        )
    end

    # User Story 1: Describe a task in plain language

    describe 'associations and validations' do
        it 'belongs to a user' do
        association = described_class.reflect_on_association(:user)

        expect(association&.macro).to eq(:belongs_to)
        end

        it 'optionally belongs to a business contact' do
        association = described_class.reflect_on_association(:business)

        expect(association&.macro).to eq(:belongs_to)
        expect(association.options[:class_name]).to eq('BusinessContact')
        expect(association.options[:optional]).to be(true)
        end

        it 'requires a task description and an associated user' do
        request.task_description = ''
        request.user = nil

        expect(request).not_to be_valid
        expect(request.errors[:task_description]).to be_present
        expect(request.errors[:user]).to be_present
        end

        it 'rejects a whitespace-only task description' do
        request.task_description = '   '

        expect(request).not_to be_valid
        expect(request.errors[:task_description]).to be_present
        end

        it 'accepts a valid task description' do
        expect(request).to be_valid
        end
    end

    describe 'task description persistence' do
        it 'preserves the complete task description, including Unicode, punctuation, line breaks, and specific details' do
        description = "Cancel my Premium subscription before December 15.\nConfirmation: ABC123 – €"

        request = described_class.create!(
            user: user,
            task_description: description
        )

        expect(request.reload.task_description).to eq(description)
        end

        it 'allows a request to be created without a selected provider' do
        request.save!

        expect(request.reload.business).to be_nil
        end
    end

    # User Story 2: Review and confirm call details

    describe 'AI-prepared call details' do
        it 'persists the interpreted task, provider name, and subscription details' do
        request.assign_attributes(
            interpreted_task: 'Cancel the subscription',
            provider_name: 'Example Provider',
            subscription_details: 'Premium subscription'
        )

        request.save!
        request.reload

        expect(request.interpreted_task).to eq('Cancel the subscription')
        expect(request.provider_name).to eq('Example Provider')
        expect(request.subscription_details).to eq('Premium subscription')
        end
    end

    describe 'call confirmation' do
        it 'requires all prepared details before confirmation' do
        {
            interpreted_task: '',
            provider_name: 'Example Provider',
            subscription_details: 'Premium subscription'
        }.each do |missing_field, _|
            request.assign_attributes(
            interpreted_task: 'Cancel the subscription',
            provider_name: 'Example Provider',
            subscription_details: 'Premium subscription'
            )

            request.public_send("#{missing_field}=", '')

            expect(request.valid?(:confirmation)).to be(false)
            expect(request.errors[missing_field]).to be_present
        end
        end

        it 'accepts complete prepared details for confirmation' do
        request.assign_attributes(
            interpreted_task: 'Cancel the subscription',
            provider_name: 'Example Provider',
            subscription_details: 'Premium subscription'
        )

        expect(request.valid?(:confirmation)).to be(true)
        end

        it 'does not start a call merely by saving or validating the request' do
        request.assign_attributes(
            interpreted_task: 'Cancel the subscription',
            provider_name: 'Example Provider',
            subscription_details: 'Premium subscription'
        )

        request.save!
        request.valid?(:confirmation)

        expect(request.reload.call_started).to be(false)
        end
    end

    # User Story 3: Select a target for the call

    describe 'provider selection' do
        it 'persists the selected provider' do
        request.business = provider
        request.save!

        expect(request.reload.business).to eq(provider)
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

        request.business = second_provider
        request.save!

        expect(request.reload.business).to eq(second_provider)
        expect(request.business).not_to eq(first_provider)
        end
    end
end
