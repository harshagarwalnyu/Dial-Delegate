# ============================================================
# USER STORY 1: Search for a company or service
# ============================================================

Given('I open the service finder') do
  visit service_finder_path
end

When('I enter {string} as the company or service') do |company|
  @company = company
  fill_in 'Company or service', with: company
end

When('I enter {string} as the location') do |location|
  @location = location
  fill_in 'Location', with: location
end

When('I submit the search') do
  click_button 'Search'
end

Then('the system should return matching businesses') do
  expect(page).to have_css('.business-result')
end

Given('matching businesses are found') do
  @businesses = [
    BusinessContact.create!(
      business_name: 'Netflix',
      location: 'New York, NY',
      phone_number: '18005854200',
      category: 'Netflix support'
    ),
    BusinessContact.create!(
      business_name: 'Netflix Customer Support',
      location: 'New York, NY',
      phone_number: '18005854201',
      category: 'Netflix support'
    )
  ]
end

When('the search results are displayed') do
  visit service_finder_path
  fill_in 'Company or service', with: 'Netflix support'
  fill_in 'Location', with: 'New York, NY'
  click_button 'Search'
end

Then('each result should display its business name') do
  @businesses.each do |business|
    expect(page).to have_content(business.business_name)
  end
end

Then('each result should display its location') do
  @businesses.each do |business|
    expect(page).to have_content(business.location)
  end
end

When('I enter a location without a company or service description') do
  fill_in 'Location', with: 'New York, NY'
end

Then('I should see a search validation message') do
  expect(page).to have_content(/company or service.*required|required/i)
end

Then('the search should not be executed') do
  # The form must remain available, and no result row should be rendered.
  expect(page).to have_field('Company or service')
  expect(page).to have_css('form')
  expect(page).not_to have_css('.business-result')
end

When('I search for {string} in {string}') do |company, location|
  @company = company
  @location = location
  fill_in 'Company or service', with: company
  fill_in 'Location', with: location
  click_button 'Search'
end

Then('no matching businesses are found') do
  expect(page).to have_css('form')
  expect(page).not_to have_css('.business-result')
end

Then('I should see a message indicating that no matches were found') do
  expect(page).to have_content(/no matching businesses found|no results/i)
end

Then('I should be able to revise my search') do
  expect(page).to have_field('Company or service', with: @company)
  expect(page).to have_field('Location', with: @location)
end

# ============================================================
# USER STORY 2: Review matching businesses and contact details
# ============================================================

Given('the search returns one or more businesses') do
  @businesses = [
    BusinessContact.create!(
      business_name: 'Netflix',
      location: 'New York, NY',
      phone_number: '18005854200',
      category: 'Streaming services'
    ),
    BusinessContact.create!(
      business_name: 'Hulu',
      location: 'New York, NY',
      phone_number: '18004854854',
      category: 'Streaming services'
    )
  ]
end

When('I view the search results') do
  visit service_finder_path
  fill_in 'Company or service', with: 'Streaming services'
  fill_in 'Location', with: 'New York, NY'
  click_button 'Search'
end

Then('the details should include its phone number') do
  @businesses.each do |business|
    expect(page).to have_content(business.phone_number)
  end
end

Then('each result should display its available phone number') do
  @businesses.each do |business|
    expect(page).to have_content(business.phone_number)
  end
end

Given('multiple businesses match my search') do
  @businesses = [
    BusinessContact.create!(
      business_name: 'Netflix',
      location: 'New York, NY',
      phone_number: '18005854200',
      category: 'Streaming services'
    ),
    BusinessContact.create!(
      business_name: 'Netflix Support',
      location: 'New York, NY',
      phone_number: '18005854201',
      category: 'Streaming services'
    )
  ]
end

When('I review the search results') do
  visit service_finder_path
  fill_in 'Company or service', with: 'Netflix'
  fill_in 'Location', with: 'New York, NY'
  click_button 'Search'
end

Then('I should be able to distinguish each business') do
  @businesses.each do |business|
    expect(page).to have_content(business.business_name)
    expect(page).to have_content(business.location)
  end
end

Then('I should be able to select an individual business') do
  expect(page).to have_css('.business-result input[type="radio"], .business-result button')
end

Given('a matching business has no available phone number') do
  # Saved without validation: a business added before the directory required a phone number (feature 12).
  @business = BusinessContact.new(
    business_name: 'Netflix',
    location: 'New York, NY',
    phone_number: nil,
    category: 'Streaming services'
  ).tap { |business| business.save!(validate: false) }
end

When('I view its search result') do
  visit service_finder_path
  fill_in 'Company or service', with: 'Netflix'
  fill_in 'Location', with: 'New York, NY'
  click_button 'Search'
end

Then('the system should identify the missing phone number') do
  expect(page).to have_css('.business-result', text: @business.business_name)
  within('.business-result', text: @business.business_name) do
    expect(page).to have_content(/phone number unavailable|no phone number/i)
  end
end

Then('I should not be able to select that business for calling') do
  within('.business-result', text: @business.business_name) do
    expect(page).not_to have_css('input[type="radio"]:enabled')
    expect(page).not_to have_css('button:enabled')
  end
end

Given('multiple search results have the same or similar names') do
  @businesses = [
    BusinessContact.create!(
      business_name: 'Netflix',
      location: 'New York, NY',
      phone_number: '18005854200',
      category: 'Streaming services'
    ),
    BusinessContact.create!(
      business_name: 'Netflix',
      location: 'New York, NY - Brooklyn',
      phone_number: '18005854201',
      category: 'Streaming services'
    )
  ]
end

Then('each result should display distinguishing details') do
  expect(page).to have_css('.business-result', count: 2)
  @businesses.each do |business|
    expect(page).to have_css(
      '.business-result',
      text: business.location
    )

    expect(page).to have_css(
      '.business-result',
      text: business.phone_number
    )
  end
end

Then('the details should include its location or phone number') do
  @businesses.each do |business|
    expect(page).to have_content(business.location).or have_content(business.phone_number)
  end
end

# ============================================================
# USER STORY 3: Confirm or correct the selected business
# ============================================================

Given('I have selected a business with a valid phone number') do
  @business = BusinessContact.create!(
    business_name: 'Netflix',
    location: 'New York, NY',
    phone_number: '18005854200',
    category: 'Streaming services'
  )

  @call_request = CallRequest.create!(
    user: @current_user,
    task_description: 'Cancel Netflix subscription'
  )

  visit service_finder_path
  fill_in 'Company or service', with: 'Netflix'
  fill_in 'Location', with: 'New York, NY'
  click_button 'Search'
  within('.business-result', text: @business.business_name) do
    click_button 'Select'
  end
end

When('I confirm the selected business') do
  click_button 'Confirm'
end

Then('the call request should be associated with that business') do
  expect(@call_request.reload.business).to eq(@business)
end

Then('the call request should contain its displayed phone number') do
  expect(@call_request.reload.business.phone_number).to eq(@business.phone_number)
end

Given('I have selected a business') do
  @business = BusinessContact.create!(
    business_name: 'Netflix',
    location: 'New York, NY',
    phone_number: '18005854200',
    category: 'Streaming services'
  )
  @second_business = BusinessContact.create!(
    business_name: 'Hulu',
    location: 'New York, NY',
    phone_number: '18004854854',
    category: 'Streaming services'
  )

  @call_request = CallRequest.create!(
    user: @current_user,
    task_description: 'Cancel a streaming subscription'
  )

  visit service_finder_path
  fill_in 'Company or service', with: 'Streaming services'
  fill_in 'Location', with: 'New York, NY'
  click_button 'Search'
  within('.business-result', text: @business.business_name) do
    click_button 'Select'
  end
end

When('I return to the search results') do
  click_link 'Back to results'
end

When('I select another business') do
  within('.business-result', text: @second_business.business_name) do
    click_button 'Select'
  end
end

Then('the updated business selection should be displayed') do
  expect(page).to have_content(@second_business.business_name)
end

Then('I should be able to confirm the updated selection') do
  expect(page).to have_button('Confirm')
end

Given('I have selected a business without a valid phone number') do
  # Saved without validation: a business added before the directory required a phone number (feature 12).
  @business = BusinessContact.new(
    business_name: 'Netflix',
    location: 'New York, NY',
    phone_number: nil,
    category: 'Streaming services'
  ).tap { |business| business.save!(validate: false) }

  @call_request = CallRequest.create!(
    user: @current_user,
    task_description: 'Cancel Netflix subscription'
  )
  @call_request.update!(business: @business)
  visit service_finder_path
  fill_in 'Company or service', with: 'Netflix'
  fill_in 'Location', with: 'New York, NY'
  click_button 'Search'
end

When('I attempt to confirm the selected business') do
  click_button 'Confirm'
end

Then('I should see a message explaining the phone number issue') do
  expect(page).to have_content(/phone number.*(missing|unavailable|invalid)/i)
end

Then('no call record should be created') do
  expect(Call.where(call_request_id: @call_request.id)).to be_empty
end

When('I do not confirm the selected business or cancel the request') do
  click_button 'Cancel'
end
