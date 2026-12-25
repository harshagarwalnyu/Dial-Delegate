# Page names used by features/11_ThirdPartyIntegrations.feature.
# Kept in its own module (instead of editing paths.rb) so parallel feature
# branches don't conflict. Unknown names fall through to NavigationHelpers.
module ThirdPartyIntegrationPaths
  def path_to(page_name)
    case page_name
    when /^the integrations page$/
      "/integrations"
    else
      super
    end
  end
end

World(ThirdPartyIntegrationPaths)
