# Step definitions for features/12_BusinessContactDirectory.feature.
#
# Page names ("the business directory page", "the new business page",
# "the edit page for ...") are mapped in features/support/paths.rb.
# Sign-in comes from authentication_steps.rb ("I am signed in as an employee").
# The staff directory is under /staff/business_contacts, because feature 0
# already lets regular users read /business_contacts.
#
# View contract: the directory table has a data-business-directory attribute
# and one <tr> per active business.

def business_named(name)
  BusinessContact.find_by!(business_name: name)
end

def business_directory_row(name)
  find("[data-business-directory]").find("tr", text: name)
end

# ---------- Existing businesses ----------

Given("the following business contacts exist:") do |table|
  table.hashes.each do |row|
    BusinessContact.create!(row)
  end
end

Given("the business {string} has an average hold time of {int} minutes and was last called on {string}") do |name, minutes, date|
  business_named(name).update!(
    avg_hold_time: minutes * 60,
    last_called_at: Time.zone.parse("#{date} 15:30")
  )
end

Given("the business {string} has call history") do |name|
  business = business_named(name)
  caller = User.create!(
    first_name: "Past",
    last_name: "Caller",
    email: "past.caller@example.com",
    password: TEST_PASSWORD,
    role: "user",
    subscription_tier: "free"
  )
  call_request = CallRequest.create!(
    user_id: caller.id,
    business_id: business.id,
    task_description: "Ask #{name} why my bill went up",
    status: "completed"
  )
  @history_call = Call.create!(
    call_request_id: call_request.id,
    business_contact_id: business.id,
    phone_number_dialed: business.phone_number,
    start_time: 2.days.ago,
    end_time: 2.days.ago + 4.minutes,
    duration: 240,
    outcome_status: "completed"
  )
end

# ---------- Actions ----------

When("I press {string} for {string}") do |button, name|
  within(business_directory_row(name)) do
    click_button(button)
  end
end

When("staff archive the business {string}") do |name|
  business_named(name).update!(archived_at: Time.current)
end

When("I send a request to delete the business {string}") do |name|
  page.driver.submit :delete, staff_business_contact_path(business_named(name)), {}
end

# ---------- Directory page ----------

Then("the business directory should list {string} with the phone number {string}") do |name, phone|
  expect(business_directory_row(name)).to have_content(phone)
end

Then("the business directory should not list {string}") do |name|
  within("[data-business-directory]") do
    expect(page).not_to have_css("tr", text: name)
  end
end

Then("the form should not let me edit the call statistics") do
  expect(page).to have_field("Business name")
  expect(page).not_to have_field("Average hold time")
  expect(page).not_to have_field("Last called")
end

# rack_test does not run JavaScript, so this checks the prompt the browser
# would show from the Delete button's form.
Then("pressing {string} for {string} should first ask {string}") do |button, name, question|
  form = business_directory_row(name).find_button(button).ancestor("form")
  expect(form["onsubmit"]).to eq("return confirm(#{question.to_json})")
end

Then("{string} should not be offered as a provider for new call requests") do |name|
  visit new_call_request_path
  expect(page).not_to have_css("option", text: name)
end

# ---------- Saved records ----------

Then("the business {string} should be saved with the phone number {string}") do |name, phone|
  expect(business_named(name).phone_number).to eq(phone)
end

Then("no business contact should be saved") do
  expect(BusinessContact.count).to eq(0)
end

Then("there should be only {int} business contact(s) with the phone number {string}") do |count, phone|
  expect(BusinessContact.where(phone_number: phone).count).to eq(count)
end

Then("the business {string} should still be saved in the directory") do |name|
  business = BusinessContact.find_by(business_name: name)
  expect(business).to be_present
  expect(business.archived_at).to be_nil
end

Then("the business {string} should still have an average hold time of {int} minutes and a last called date of {string}") do |name, minutes, date|
  business = business_named(name)
  expect(business.avg_hold_time).to eq(minutes * 60)
  expect(business.last_called_at.to_date).to eq(Date.parse(date))
end

Then("the business {string} should no longer exist") do |name|
  expect(BusinessContact.exists?(business_name: name)).to be(false)
end

Then("the business {string} should be archived with its call history kept") do |name|
  business = business_named(name)
  expect(business.archived_at).to be_present
  expect(@history_call.reload.business_contact_id).to eq(business.id)
end

Then("an audit log entry should record that I changed the phone number of {string} from {string} to {string}") do |name, from, to|
  business = business_named(name)
  entry = AuditLog.where(auditable_type: "BusinessContact", auditable_id: business.id, action: "update")
                  .order(:created_at).last

  expect(entry).to be_present
  expect(entry.actor_id).to eq(@current_user.id)
  expect(entry.actor_role).to eq(@current_user.role)
  expect(entry.audited_changes["phone_number"]).to eq([ from, to ])
end

Then("no call request should be saved for {string}") do |name|
  expect(CallRequest.where(business_id: business_named(name).id)).to be_empty
end
