require 'rails_helper'

RSpec.describe User, type: :model do
    describe 'registration validations' do
        it 'requires a first name' do
            user = User.new(
                first_name: nil,
                last_name: 'User',
                email: 'test@example.com',
                password: TEST_PASSWORD
            )
            user.valid?
            expect(user.errors[:first_name]).to include("can't be blank")
        end

        it 'requires a last name' do
            user = User.new(
                first_name: 'Test',
                last_name: nil,
                email: 'test@example.com',
                password: TEST_PASSWORD
            )
            user.valid?
            expect(user.errors[:last_name]).to include("can't be blank")
        end

        it 'requires an email' do
            user = User.new(
                first_name: 'Test',
                last_name: 'User',
                email: nil,
                password: TEST_PASSWORD
            )
            user.valid?
            expect(user.errors[:email]).to include("can't be blank")
        end

        it 'requires a valid email format' do
            user = User.new(
                first_name: 'Test',
                last_name: 'User',
                email: 'invalid-email',
                password: TEST_PASSWORD
            )
            user.valid?
            expect(user.errors[:email]).to include("is invalid")
        end

        it 'requires a unique email address' do
            User.create!(
                first_name: 'Existing',
                last_name: 'User',
                email: 'existing@example.com',
                password: TEST_PASSWORD
            )

            duplicate = User.new(
                first_name: 'New',
                last_name: 'User',
                email: 'existing@example.com',
                password: TEST_PASSWORD
            )
            duplicate.valid?
            expect(duplicate.errors[:email]).to include("has already been taken")
        end
        it 'normalizes email addresses' do
            user = User.new(
                first_name: 'Test',
                last_name: 'User',
                email: '  TEST@NYU.EDU  ',
                password: TEST_PASSWORD
            )

            expect(user.email).to eq('test@nyu.edu')
        end
    end

    describe 'password authentication' do
        let(:user) do
            User.new(
            first_name: 'Test',
            last_name: 'User',
            email: 'test@example.com',
            password: TEST_PASSWORD
            )
        end

        it 'supports setting a password' do
            expect(user).to respond_to(:password=)
        end

        it 'supports password confirmation' do
            expect(user).to respond_to(:password_confirmation=)
        end

        it 'supports authenticating a user' do
            expect(user).to respond_to(:authenticate)
        end

        it 'authenticates users with the correct password' do
            user = User.create!(
                first_name: 'Test',
                last_name: 'User',
                email: 'test@example.com',
                password: TEST_PASSWORD,
                password_confirmation: TEST_PASSWORD
            )

            expect(user.authenticate(TEST_PASSWORD)).to eq(user)
        end

        it 'rejects users with an incorrect password' do
            user = User.create!(
                first_name: 'Test',
                last_name: 'User',
                email: 'test@example.com',
                password: TEST_PASSWORD,
                password_confirmation: TEST_PASSWORD
            )

            expect(user.authenticate('WrongPassword123!')).to be false
        end
    end

    describe 'account updates' do
        it 'rejects an invalid email address' do
            user = User.new(
                first_name: 'Test',
                last_name: 'User',
                email: 'invalid-email',
                password: TEST_PASSWORD
            )
            user.valid?
            expect(user.errors[:email]).to include("is invalid")
        end

        it 'accepts a valid email address update' do
            user = User.create!(
                first_name: 'Test',
                last_name: 'User',
                email: 'test@example.com',
                password: TEST_PASSWORD
            )

            expect(user.update(email: 'updated@example.com')).to be true
            expect(user.reload.email).to eq('updated@example.com')
        end

        it 'preserves the existing email when an invalid update is attempted' do
            user = User.create!(
                first_name: 'Test',
                last_name: 'User',
                email: 'test@example.com',
                password: TEST_PASSWORD
            )

            expect(user.update(email: 'invalid-email')).to be false
            expect(user.reload.email).to eq('test@example.com')
        end

        it 'allows an account to retain its existing email address' do
            user = User.create!(
                first_name: 'Test',
                last_name: 'User',
                email: 'test@example.com',
                password: TEST_PASSWORD
            )

            expect(user.save).to be true
            expect(user.reload.email).to eq('test@example.com')
        end
    end
end
