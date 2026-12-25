# Step definitions for features/14_UserRoleManagement.feature.
#
# View contract these steps rely on:
#   - the accounts table on /admin/users has id="users-table" with one <tbody> row per account
#   - each row shows the account's full name, email, role name and status,
#     e.g. "Alice Nguyen", "alice@example.com", "User" and "Active"

def account(email)
  User.find_by!(email: email)
end

def users_table_row(email)
  within("#users-table") { find("tbody tr", text: email) }
end

def visit_manage_page(user)
  visit "/admin/users/#{user.id}"
end

# ---------- Accounts ----------

Given("these accounts are registered:") do |table|
  table.hashes.each do |row|
    attrs = row.to_h.symbolize_keys
    # The users table has no status or password column yet (added by this
    # feature and feature 8). Only set them once the model supports them.
    attrs.delete(:status) unless User.column_names.include?("status")
    attrs[:password] = TEST_PASSWORD if User.new.respond_to?(:password=)
    User.create!(attrs)
  end
end

# ---------- Navigation that depends on the signed-in admin ----------

Given("I am on my own manage page") do
  visit_manage_page(@current_user)
end

When("I go to my own manage page") do
  visit_manage_page(@current_user)
end

# ---------- Requests outside the UI ----------

# Not reachable through the role select, so it goes straight to the driver.
# The scenario has no @allow-rescue tag on purpose: if the controller raises
# instead of showing the validation error, Cucumber fails the scenario.
When("a role change to {string} is submitted for {string}") do |role, email|
  page.driver.submit :patch, "/admin/users/#{account(email).id}", { user: { role: role } }
end

When("{string} tries to sign in") do |email|
  Capybara.reset_session!
  visit "/session/new"
  fill_in "Email", with: email
  fill_in "Password", with: TEST_PASSWORD
  click_button "Sign in"
end

Then("I should not be signed in") do
  # A refused sign-in leaves the form on screen and offers no way to sign out.
  expect(page).to have_field("Password")
  expect(page).to have_no_button("Sign out")
  expect(page).to have_no_link("Sign out")
end

# ---------- Users table ----------

Then("the users table should list {string} with {string} as {string} and {string}") do |full_name, email, role_name, status_name|
  row = users_table_row(email)
  expect(row).to have_content(full_name)
  expect(row).to have_content(role_name)
  expect(row).to have_content(status_name)
end

Then("the users table should include {string}") do |email|
  within("#users-table") { expect(page).to have_content(email) }
end

Then("the users table should not include {string}") do |email|
  within("#users-table") { expect(page).not_to have_content(email) }
end

Then("the users table should have exactly {int} row(s)") do |count|
  expect(page).to have_css("#users-table tbody tr", count: count)
end

Then("the users table should have no rows") do
  expect(page).not_to have_css("#users-table tbody tr")
end

# ---------- Account state ----------

Then("the account {string} should have the role {string}") do |email, role|
  expect(account(email).role).to eq(role)
end

Then("my account should still have the role {string}") do |role|
  expect(@current_user.reload.role).to eq(role)
end

Then("the account {string} should have the status {string}") do |email, status|
  expect(account(email).status).to eq(status)
end

Then("the account {string} should still exist") do |email|
  expect(User.exists?(email: email)).to be(true)
end

Then("the account {string} should no longer exist") do |email|
  expect(User.exists?(email: email)).to be(false)
end
