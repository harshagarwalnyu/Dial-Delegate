module ApplicationHelper
  # Staff and admins see the pages that only they can open.
  def nav_links
    links = [
      [ "Requests", call_requests_path ],
      [ "New request", new_call_request_path ],
      [ "Find a business", service_finder_path ],
      [ "Updates", user_updates_path ],
      [ "Alerts", update_preferences_path ],
      [ "Integrations", integrations_path ],
      [ "Subscription", subscription_path ],
      [ "Usage", usage_path ]
    ]
    if %w[employee admin].include?(current_user.role)
      links << [ "Call reviews", call_reviews_path ] << [ "Directory", staff_business_contacts_path ]
    end
    links << [ "Users", admin_users_path ] if current_user.role == "admin"
    links
  end
end
