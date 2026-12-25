# Page names used by features/13_CallQualityReview.feature.
# Kept in its own module (instead of editing paths.rb) so parallel feature
# branches don't conflict. Unknown names fall through to NavigationHelpers.
module CallQualityReviewPaths
  def path_to(page_name)
    case page_name
    when /^the call review queue page$/
      "/call_reviews"
    when /^the call review page for "(.*)"$/
      business = BusinessContact.find_by!(business_name: Regexp.last_match(1))
      "/call_reviews/#{Call.find_by!(business_contact_id: business.id).id}"
    else
      super
    end
  end
end

World(CallQualityReviewPaths)
