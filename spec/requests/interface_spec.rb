require "rails_helper"

RSpec.describe "Interface", type: :request do
  def sign_in(role: "user", tier: "pro")
    user = User.create!(first_name: "Pat", last_name: "Lee", email: "pat@example.com", password: "password123",
                        role: role, subscription_tier: tier)
    post session_path, params: { email: user.email, password: "password123" }
    user
  end

  def nav_labels
    Nokogiri::HTML(response.body).css(".site-nav a").map(&:text)
  end

  it "shows no navigation to visitors" do
    get root_path
    expect(nav_labels).to be_empty
  end

  { "user" => [], "employee" => [ "Call reviews", "Directory" ],
    "admin" => [ "Call reviews", "Directory", "Users" ] }.each do |role, staff_links|
    it "shows #{role} accounts only the pages they can open" do
      sign_in(role: role)
      get root_path

      expect(nav_labels & [ "Call reviews", "Directory", "Users" ]).to eq(staff_links)
      Nokogiri::HTML(response.body).css(".site-nav a").each do |link|
        get link["href"]
        expect(response).to have_http_status(:ok), link["href"]
      end
    end
  end

  it "links each account in user management to its own page" do
    admin = sign_in(role: "admin")
    get admin_users_path

    expect(Nokogiri::HTML(response.body).at_css("#users-table a")["href"]).to eq(admin_user_path(admin))
  end

  describe "a call request" do
    let(:user) { sign_in }
    let(:business) { BusinessContact.create!(business_name: "City Gym", category: "Gym", phone_number: "+12125550100") }
    let(:call_request) { user.call_requests.create!(task_description: "Cancel my gym", business: business) }
    let(:page) { Nokogiri::HTML(response.body) }

    it "fills the review form from what the user already gave" do
      get call_request_path(call_request)

      expect(page.at_css("[name='call_request[interpreted_task]']").text.strip).to eq("Cancel my gym")
      expect(page.at_css("[name='call_request[provider_name]']")["value"]).to eq("City Gym")
    end

    it "refreshes and links to the live transcript during a call, with no form to resend" do
      call_request.update!(status: "in_progress", call_started: true, confirmed_at: Time.current)
      call = call_request.calls.create!(start_time: Time.current)
      get call_request_path(call_request)

      expect(page.at_css("meta[http-equiv=refresh]")).to be_present
      expect(page.at_css("a[href='#{live_transcript_path(call)}']")).to be_present
      expect(page.at_css("[name='call_request[interpreted_task]']")).to be_nil
    end

    it "says when the next attempt is, and stops refreshing" do
      call_request.update!(status: "in_progress", call_started: true, confirmed_at: Time.current)
      call = call_request.calls.create!(start_time: 1.minute.ago, end_time: Time.current, outcome_status: "no_answer")
      FollowUp.schedule(call, Time.zone.local(2030, 1, 8, 15, 30))
      get call_request_path(call_request)

      expect(response.body).to include("try again at 3:30 PM")
      expect(page.at_css("meta[http-equiv=refresh]")).to be_nil
    end
  end
end
