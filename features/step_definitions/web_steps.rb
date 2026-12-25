# Shared, generic steps used by every team member's feature files.
# Add feature-specific steps in your own *_steps.rb file instead of here,
# so we don't end up with duplicate (ambiguous) step definitions.
#
# Page names like "the business directory page" are mapped to URLs in
# features/support/paths.rb.

Given("I am on {page}") do |page_name|
  visit path_to(page_name)
end

When("I go to {page}") do |page_name|
  visit path_to(page_name)
end

When("I follow {string}") do |link|
  click_link(link)
end

When("I press {string}") do |button|
  click_button(button)
end

When("I fill in {string} with {string}") do |field, value|
  fill_in(field, with: value)
end

When("I select {string} from {string}") do |option, field|
  select(option, from: field)
end

When("I check {string}") do |field|
  check(field)
end

When("I uncheck {string}") do |field|
  uncheck(field)
end

Then("I should see {string}") do |text|
  expect(page).to have_content(text)
end

Then("I should not see {string}") do |text|
  expect(page).not_to have_content(text)
end

Then("I should see a {string} button") do |button|
  expect(page).to have_button(button)
end

Then("I should not see a {string} button") do |button|
  expect(page).not_to have_button(button)
end

Then("I should be on {page}") do |page_name|
  expect(page).to have_current_path(path_to(page_name), ignore_query: true)
end
