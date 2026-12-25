# Page names used by features/10_UsageDashboard.feature.
# Kept in its own module (instead of editing paths.rb) so parallel feature
# branches don't conflict. Unknown names fall through to NavigationHelpers.
require_relative "paths"

module UsageDashboardPaths
  def path_to(page_name)
    case page_name
    when /^the usage dashboard page$/
      "/usage"
    else
      super
    end
  end
end

# Cucumber does not load support files in a fixed order, and World() extends
# the world in load order, so NavigationHelpers could end up shadowing this
# module. Prepending to NavigationHelpers keeps this mapping first either way.
NavigationHelpers.prepend(UsageDashboardPaths)
