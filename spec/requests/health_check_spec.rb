require "rails_helper"

# Smoke test for the RSpec setup: proves rails_helper boots the app and
# request specs can hit a route.
RSpec.describe "Health check", type: :request do
  describe "GET /up" do
    it "returns 200 when the app boots" do
      get rails_health_check_path

      expect(response).to have_http_status(:ok)
    end
  end
end
