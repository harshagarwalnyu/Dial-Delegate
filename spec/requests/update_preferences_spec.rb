require "rails_helper"

RSpec.describe "Update preferences", type: :request do
  let(:password) { "Password123!" }
  let(:user) do
    User.create!(
      first_name: "Updates",
      last_name: "Tester",
      email: "updates-request@example.com",
      password: password
    )
  end

  it "saves Weekly when a signed-in user selects it" do
    post "/session", params: { email: user.email, password: password }

    patch "/update_preferences", params: {
      update_preference: { recap_frequency: "weekly" }
    }

    expect(response).to redirect_to("/update_preferences")
    expect(UpdatePreference.find_by!(user: user).recap_frequency).to eq("weekly")
  end
  it "saves completed and failed call alert preferences" do
    post "/session", params: { email: user.email, password: password }

    patch "/update_preferences", params: {
      update_preference: { completed_calls: "1", failed_calls: "0" }
    }

    expect(response).to redirect_to("/update_preferences")

    preference = UpdatePreference.find_by!(user: user)
    expect(preference.completed_calls).to eq(true)
    expect(preference.failed_calls).to eq(false)
  end

  it "rejects an unsupported frequency and preserves the saved value" do
    preference = UpdatePreference.create!(user: user, recap_frequency: "weekly")
    post "/session", params: { email: user.email, password: password }

    patch "/update_preferences", params: {
      update_preference: { recap_frequency: "hourly" }
    }

    expect(response).to have_http_status(422)
    expect(preference.reload.recap_frequency).to eq("weekly")
  end

  it "redirects a signed-out visitor to sign in" do
    patch "/update_preferences", params: {
      update_preference: { recap_frequency: "weekly" }
    }

    expect(response).to redirect_to("/session/new")
  end
end
