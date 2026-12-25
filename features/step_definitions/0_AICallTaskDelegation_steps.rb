# ============================================================
# USER STORY 1: Describe a task in plain language
# ============================================================

Given('I am creating a new call request') do
  @call_request_count = CallRequest.where(user: @current_user).count
  visit new_call_request_path
end

When('I enter {string}') do |description|
  @description = description
  fill_in 'Task description', with: description
end

When('I submit the task') do
  click_button 'Submit'
end

Then(/^(?:a|the) call request should be created$/) do
  expect(CallRequest.where(user: @current_user).count).to eq(@call_request_count + 1)
end

Then('the request should contain my task description') do
  expect(CallRequest.last.task_description).to eq(@description)
end

Then('I should see a confirmation message') do
  expect(page).to have_content('Call request created successfully')
end

Then('the call request should preserve the date {string}') do |date|
  expect(CallRequest.last.task_description).to include(date)
end

Then('the call request should preserve the subscription plan {string}') do |plan|
  expect(CallRequest.last.task_description).to include(plan)
end

Then('the call request should preserve the confirmation number {string}') do |number|
  expect(CallRequest.last.task_description).to include(number)
end

When('I enter an empty task description') do
  @description = ''
  fill_in 'Task description', with: ''
end

Then('no call request should be created') do
  expect(CallRequest.where(user: @current_user).count).to eq(@call_request_count)
end

When('I enter a description containing Unicode characters, punctuation, and line breaks') do
  @description = "Cancel my Netflix subscription – perché?\nPlease confirm! €"
  fill_in 'Task description', with: @description
end

Then('the original description should be preserved without corruption') do
  actual = CallRequest.last.task_description

  expect(actual.gsub("\r\n", "\n"))
    .to eq(@description.gsub("\r\n", "\n"))
end

Then('I should see a validation message') do
  expect(page).to have_content(/description.*blank|required/i)
end

Then('I should see validation messages identifying the required corrections') do
  expect(page).to have_content(/required|invalid|missing/i)
end


# ============================================================
# USER STORY 2: Review and confirm call details
# ============================================================

Given('I have submitted a call request') do
  @call_request = CallRequest.create!(
    user: @current_user,
    task_description: 'Cancel my Netflix Premium subscription'
  )
end

Given('the AI has prepared the call details') do
  @call_request.update!(
    interpreted_task: 'Cancel Netflix Premium',
    provider_name: 'Netflix',
    subscription_details: 'Premium subscription'
  )
end

When('I review the prepared request') do
  visit call_request_path(@call_request)
end

Then('I should see the interpreted task') do
  expect(page).to have_content(@call_request.interpreted_task)
end

Then('I should see the selected subscription provider') do
  expect(page).to have_content(@call_request.provider_name)
end

Then('I should see the relevant subscription details') do
  expect(page).to have_content(@call_request.subscription_details)
end

Then('the call should not have started') do
  expect(@call_request.reload.call_started).to be false
end

When('I correct the misunderstood information') do
  @corrected_task = 'Cancel Netflix Standard subscription'
  fill_in 'Interpreted task', with: @corrected_task
end

When('I confirm the updated details') do
  click_button 'Confirm'
end

Then('the updated details should be saved') do
  expect(@call_request.reload.interpreted_task).to eq(@corrected_task)
end

Then('the updated details should be used for the call') do
  # Verify the confirmed details are persisted for the call request.
  expect(@call_request.reload.interpreted_task).to eq(@corrected_task)
end

Given('required call details are missing or invalid') do
  @call_request.update_column(:interpreted_task, '')
end

When('I attempt to confirm the request') do
  visit call_request_path(@call_request)
  click_button 'Confirm'
end

When('I leave the review or cancel the request') do
  visit call_request_path(@call_request)
  click_button 'Cancel'
end


# ============================================================
# USER STORY 3: Select a target for the call
# ============================================================

Given('eligible subscription providers are available') do
  @provider = BusinessContact.create!(
    business_name: 'Netflix',
    phone_number: '18005854200',
    category: 'Subscriptions'
  )
end

When('I select a subscription provider') do
  select 'Netflix', from: 'Subscription provider'
  @selected_provider = @provider
end

Then('the request should be associated with the selected provider') do
  expect(CallRequest.last.business).to eq(@selected_provider)
end

When('I review a subscription provider') do
  visit business_contact_path(@provider)
end

Then('I should see its business name') do
  expect(page).to have_content(@provider.business_name)
end

Then('I should see its phone number') do
  expect(page).to have_content(@provider.phone_number)
end

Given('no eligible subscription providers are available') do
  # Isolate this scenario from any previously created test providers.
  BusinessContact.destroy_all
end

When('I attempt to find or select a provider') do
  visit new_call_request_path
end

Then('I should see a message indicating that no eligible provider was found') do
  expect(page).to have_content(/no eligible provider/i)
end

Given('multiple eligible providers have the same name') do
  @provider_one = BusinessContact.create!(
    business_name: 'Netflix',
    phone_number: '1111111111',
    category: 'Subscriptions'
  )

  @provider_two = BusinessContact.create!(
    business_name: 'Netflix',
    phone_number: '2222222222',
    category: 'Subscriptions'
  )
end

When('I select a provider using its distinguishing details') do
  visit new_call_request_path

  select 'Netflix - (222) 222-2222', from: 'Subscription provider'

  @selected_provider = @provider_two
end

Then('the call request should be associated with the exact selected provider') do
  expect(CallRequest.last.business).to eq(@selected_provider)
end

Then('it should not be associated with another matching provider') do
  expect(CallRequest.last.business).not_to eq(@provider_one)
end
