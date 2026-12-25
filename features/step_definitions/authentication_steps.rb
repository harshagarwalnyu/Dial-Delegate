# Shared sign-in steps for all roles (see spec section 2.2: user, employee, admin).
# Authentication isn't implemented yet, so these steps describe the sign-in
# flow we expect: a "/session/new" page with Email and Password fields.

TEST_PASSWORD = "Password123!".freeze

def create_user_with_role(role)
  attrs = {
    first_name: role.capitalize,
    last_name: "Tester",
    email: "#{role}@example.com",
    role: role
  }
  # The users table has no password column yet; set one once it exists.
  attrs[:password] = TEST_PASSWORD if User.new.respond_to?(:password=)
  User.create!(attrs)
end

Given("I am signed in as a(n) {word}") do |role|
  @current_user = create_user_with_role(role)
  visit "/session/new"
  fill_in "Email", with: @current_user.email
  fill_in "Password", with: TEST_PASSWORD
  click_button "Sign in"
end

Given("I am not signed in") do
  # Each scenario starts with a fresh browser session, so nothing to do.
end
