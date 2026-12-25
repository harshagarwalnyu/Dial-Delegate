# Page names used by features/14_UserRoleManagement.feature.
# Kept in its own module (instead of editing paths.rb) so parallel feature
# branches don't conflict. Unknown names fall through to NavigationHelpers.
module UserRoleManagementPaths
  def path_to(page_name)
    case page_name
    when /^the user management page$/
      "/admin/users"
    when /^the manage page for "(.*)"$/
      "/admin/users/#{User.find_by!(email: Regexp.last_match(1)).id}"
    else
      super
    end
  end
end

World(UserRoleManagementPaths)
