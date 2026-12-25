# ---------- User Story 1: Registration ----------

Given('I visit the registration form') do
  visit '/users/new'
end

When('I enter all required account details in a valid format') do
  @first_name = 'New'
  @last_name = 'Tester'
  @email = 'newuser@nyu.edu'

  fill_in 'First name', with: @first_name
  fill_in 'Last name', with: @last_name
  fill_in 'Email', with: @email
  fill_in 'Password', with: TEST_PASSWORD
  fill_in 'Password confirmation', with: TEST_PASSWORD
end

When('I submit the registration form') do
  click_button 'Sign up'
end

Then('a new account should be created') do
  @registered_user = User.find_by(email: @email)

  expect(@registered_user).not_to be_nil
  expect(@registered_user.first_name).to eq(@first_name)
  expect(@registered_user.last_name).to eq(@last_name)
end

Then('I should receive a registration confirmation') do
  expect(page).to have_content(/welcome|successfully|signed up/i)
end

Given('I have successfully registered an account') do
  @current_user = create_user_with_role('user')
end

When('I continue to the application') do
  visit '/'
end

When('I sign in using my registered account') do
  visit '/session/new'
  fill_in 'Email', with: @current_user.email
  fill_in 'Password', with: TEST_PASSWORD
  click_button 'Sign in'
end

Then('I should be able to access the features available to my account') do
  expect(page).to have_content(@current_user.email)
end

When('I omit a required field or enter invalid account details') do
  @email = 'invalid-email'

  fill_in 'Email', with: @email
  fill_in 'Password', with: TEST_PASSWORD
  fill_in 'Password confirmation', with: TEST_PASSWORD
end

Then('I should see registration errors identifying the fields that need correction') do
  expect(page).to have_content(/email.*invalid|invalid.*email/i)
end

Then('my account should not be created') do
  expect(User.find_by(email: @email)).to be_nil
end

Given('an account already exists with my email address') do
  @email = 'existing@nyu.edu'
  @existing_user = create_user_with_role('user')

  @existing_user.update!(email: @email)

  visit '/users/new'
end

When('I submit the registration form using that email address') do
  fill_in 'Email', with: @email
  click_button 'Sign up'
end

Then('I should see a message explaining that the email address is already in use') do
  expect(page).to have_content(/already been taken|already in use/i)
end

Then('a duplicate account should not be created') do
  expect(User.where(email: @email).count).to eq(1)
end


# ---------- User Story 2: Sign in ----------

Given('I have a registered account') do
  @current_user = create_user_with_role('user')
end

Given('I visit the sign-in form') do
  visit '/session/new'
end

When('I enter the correct email address and password') do
  fill_in 'Email', with: @current_user.email
  fill_in 'Password', with: TEST_PASSWORD
end

When('I submit the sign-in form') do
  click_button 'Sign in'
end

Then('I should be authenticated') do
  expect(page).to have_content(@current_user.email)
end

Then('I should be able to access my account') do
  expect(page).to have_content(@current_user.email)
end

When('I enter an incorrect email address or password') do
  fill_in 'Email', with: @current_user.email
  fill_in 'Password', with: 'WrongPassword123!'
end

Then('access should be denied') do
  expect(page).to have_content(/invalid email or password|incorrect credentials/i)
end

Then('I should see an authentication error message') do
  expect(page).to have_content(/invalid email or password|incorrect credentials/i)
end

When('I leave a required field empty') do
  fill_in 'Email', with: ''
  fill_in 'Password', with: ''
end

When('I attempt to sign in') do
  click_button 'Sign in'
end

Then('I should see a validation message identifying the missing fields') do
  expect(page).to have_content(/email.*blank|password.*blank|required/i)
end

Then('the sign-in form should remain displayed') do
  expect(page).to have_field('Email')
  expect(page).to have_field('Password')
end

When('I navigate to my calls, history, or subscription') do
  visit '/'
end

Then('I should see the information associated with my account') do
  expect(page).to have_content(@current_user.email)
end


# ---------- User Story 3: Account management ----------

Given('I am on my account profile page') do
  visit '/account/edit'
end

When('I update my account information with valid details') do
  @original_email = @current_user.email
  @updated_email = 'updated@nyu.edu'

  fill_in 'Email', with: @updated_email
end

When('I save my changes') do
  click_button 'Update'
end

Then('the updated information should be stored') do
  expect(@current_user.reload.email).to eq(@updated_email)
end

Then('I should see the updated account information') do
  expect(page).to have_content(@updated_email)
end

When('I enter invalid or incomplete account information') do
  @original_email = @current_user.email

  fill_in 'Email', with: 'invalid-email'
end

Then('I should see account errors identifying the fields that need correction') do
  expect(page).to have_content(/email.*invalid|invalid.*email/i)
end

Then('the invalid changes should not be saved') do
  expect(@current_user.reload.email).to eq(@original_email)
end

When('I save my account information without changing any fields') do
  @original_email = @current_user.email

  click_button 'Update'
end

Then('my existing account information should be preserved') do
  expect(@current_user.reload.email).to eq(@original_email)
end

Then('no unintended changes should be made') do
  expect(@current_user.reload.email).to eq(@original_email)
end

Given('I am editing my account information') do
  visit '/account/edit'
  @original_email = @current_user.email
end

When('I navigate away without saving my changes') do
  fill_in 'Email', with: 'unsaved@nyu.edu'
  visit '/'
end

Then('my existing account information should remain unchanged') do
  expect(@current_user.reload.email).to eq(@original_email)
end
