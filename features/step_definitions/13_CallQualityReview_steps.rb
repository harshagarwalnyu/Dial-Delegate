# Step definitions for features/13_CallQualityReview.feature.
#
# View contract these steps rely on:
#   - the queue table on /call_reviews has id="review-queue"
#   - the flag list on a call's review page has id="call-flags"

def business_named(name)
  BusinessContact.find_or_create_by!(business_name: name) do |business|
    # Business contacts need their own phone number (feature 12).
    business.phone_number = format("21255501%02d", BusinessContact.count)
    business.category = "General"
  end
end

def create_reviewable_call(outcome, business_name, transcript: "Agent: Hello, I am calling on behalf of a customer.")
  Call.create!(
    business_contact_id: business_named(business_name).id,
    outcome_status: outcome,
    transcript: transcript,
    start_time: 10.minutes.ago,
    end_time: 5.minutes.ago,
    duration: 300
  )
end

def call_to(business_name)
  Call.find_by!(business_contact_id: BusinessContact.find_by!(business_name: business_name).id)
end

def dispute_for(business_name)
  CallDispute.find_by!(call_id: call_to(business_name).id)
end

# Extra people in a scenario. Same password handling as the shared
# create_user_with_role helper, but with our own name and email so they never
# collide with the signed-in "employee@example.com".
def create_named_user(first_name, last_name, email, role)
  attrs = { first_name: first_name, last_name: last_name, email: email, role: role }
  attrs[:password] = TEST_PASSWORD if User.new.respond_to?(:password=)
  User.create!(attrs)
end

# ---------- Calls and disputes ----------

Given("a {string} call to {string} exists") do |outcome, business_name|
  create_reviewable_call(outcome, business_name)
end

Given("a {string} call to {string} exists with the transcript {string}") do |outcome, business_name, transcript|
  create_reviewable_call(outcome, business_name, transcript: transcript)
end

Given("a {string} call to {string} exists with no transcript") do |outcome, business_name|
  create_reviewable_call(outcome, business_name, transcript: nil)
end

Given("a {string} call to {string} has an open dispute {string}") do |outcome, business_name, reason|
  call = create_reviewable_call(outcome, business_name)
  customer = create_named_user("Dana", "Customer", "dana.customer@example.com", "user")
  CallDispute.create!(call: call, user: customer, reason: reason, status: "open")
end

Given("another employee resolves the dispute for {string} with {string}") do |business_name, note|
  @other_employee = create_named_user("Second", "Employee", "second.employee@example.com", "employee")
  # A normal Active Record save, so lock_version goes up by one. The review page
  # we already loaded still holds the old version in its form.
  dispute_for(business_name).update!(
    status: "resolved",
    resolution_note: note,
    resolved_by: @other_employee,
    resolved_at: Time.current
  )
end

# ---------- Review queue ----------

Then("I should see {string} in the review queue") do |text|
  within("#review-queue") { expect(page).to have_content(text) }
end

Then("I should not see {string} in the review queue") do |text|
  # The queue table may be missing entirely when it is empty, which also counts.
  if page.has_css?("#review-queue")
    within("#review-queue") { expect(page).not_to have_content(text) }
  else
    expect(page).to have_content("No calls need review")
  end
end

Then("the review queue should have no entries") do
  # Either the table is not rendered at all, or it has no rows.
  expect(page).to have_no_css("#review-queue tbody tr")
end

# ---------- Mistake flags ----------

Then("the call to {string} should have {int} mistake flag(s)") do |business_name, count|
  expect(CallFlag.where(call_id: call_to(business_name).id).count).to eq(count)
end

Then("the flag list should show {string} by {string}") do |category, staff_name|
  within("#call-flags") do
    expect(page).to have_content(category)
    expect(page).to have_content(staff_name)
  end
end

Then("the mistake flag on the call to {string} should have the note {string}") do |business_name, note|
  expect(CallFlag.find_by!(call_id: call_to(business_name).id).note).to eq(note)
end

Then("the flag list should show the note {string}") do |note|
  within("#call-flags") { expect(page).to have_content(note) }
end

# ---------- Disputes ----------

# Optimistic locking: the resolve form must send back the version it was
# rendered with, so the controller can reject a stale submit.
Then("the resolve form should carry the current version of the dispute for {string}") do |business_name|
  @loaded_lock_version = dispute_for(business_name).lock_version
  field = find("input[type='hidden'][name$='lock_version]'], input[type='hidden'][name='lock_version']",
               visible: false)
  expect(field.value).to eq(@loaded_lock_version.to_s)
end

Then("the dispute for the call to {string} should be resolved by {string}") do |business_name, staff_name|
  dispute = dispute_for(business_name)
  expect(dispute.status).to eq("resolved")
  expect(dispute.resolved_by.first_name + " " + dispute.resolved_by.last_name).to eq(staff_name)
  expect(page).to have_content("Resolved by #{staff_name}")
end

Then("the dispute for the call to {string} should still be open") do |business_name|
  expect(dispute_for(business_name).status).to eq("open")
end

Then("the dispute for the call to {string} should keep the note {string}") do |business_name, note|
  dispute = dispute_for(business_name)
  expect(dispute.resolution_note).to eq(note)
  expect(dispute.resolved_by).to eq(@other_employee)
end

Then("the dispute for the call to {string} should have been saved only once after the page loaded") do |business_name|
  # The other employee's save bumped the version once. If our stale submit had
  # been written too, it would be higher.
  expect(dispute_for(business_name).lock_version).to eq(@loaded_lock_version + 1)
end
