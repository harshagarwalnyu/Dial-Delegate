# Maps the page names used in feature files ("the sign in page",
# "the business directory page") to URLs. Add a `when` line for each
# new page your feature uses.
module NavigationHelpers
  def path_to(page_name)
    case page_name

    when /^the home\s?page$/
      "/"

    when /^the sign in page$/
      "/session/new"

    # ---------- 12: Business Contact Directory ----------
    when /^the business directory page$/
      "/staff/business_contacts"

    when /^the new business page$/
      "/staff/business_contacts/new"

    when /^the edit page for "(.*)"$/
      "/staff/business_contacts/#{BusinessContact.find_by!(business_name: Regexp.last_match(1)).id}/edit"

    when /^the new call request page$/
      "/call_requests/new"

    # ---------- 2: Call Status Tracking ----------
    when /^the call requests page$/
      "/call_requests"

    when /^the call request page for "(.*)"$/
      "/call_requests/#{CallRequest.find_by!(task_description: Regexp.last_match(1)).id}"

    # ---------- 13: Call Quality Review ----------
    when /^the call review queue page$/
      "/call_reviews"

    when /^the call review page for "(.*)"$/
      business = BusinessContact.find_by!(business_name: Regexp.last_match(1))
      "/call_reviews/#{Call.find_by!(business_contact_id: business.id).id}"

    else
      raise "Can't find a path for \"#{page_name}\".\n" \
            "Add a mapping for it in #{__FILE__}"
    end
  end
end

World(NavigationHelpers)

# Lets steps write {page} to capture names like "the sign in page".
ParameterType(
  name: "page",
  regexp: /the [^"]*?page(?: for "[^"]*")?/,
  transformer: ->(name) { name }
)
