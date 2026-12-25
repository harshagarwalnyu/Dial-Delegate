require "rails_helper"

RSpec.describe "Call quality review", type: :request do
  def create_account(first_name, email, role:)
    User.create!(first_name: first_name, last_name: "Tester", email: email, role: role, password: TEST_PASSWORD)
  end

  def sign_in(user)
    post "/session", params: { email: user.email, password: TEST_PASSWORD }
  end

  def call_to(business_name, outcome, transcript: "Agent: Hello, I am calling on behalf of a customer.")
    # Business contacts need their own phone number (feature 12).
    phone_number = format("21255501%02d", BusinessContact.count)
    business = BusinessContact.create!(business_name: business_name, phone_number: phone_number, category: "General")
    Call.create!(business_contact_id: business.id, outcome_status: outcome, transcript: transcript)
  end

  let(:employee) { create_account("Erin", "erin@example.com", role: "employee") }
  let(:customer) { create_account("Dana", "dana@example.com", role: "user") }

  describe "GET /call_reviews" do
    it "lists failed and disputed calls but not completed ones" do
      call_to("Comcast", "failed")
      disputed = call_to("Delta Airlines", "completed")
      CallDispute.create!(call: disputed, user: customer, reason: "Agent booked the wrong date")
      call_to("Verizon", "completed")
      sign_in(employee)

      get "/call_reviews"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Comcast", "Delta Airlines")
      expect(response.body).not_to include("Verizon")
    end

    it "shows 25 calls per page with a link to the next page" do
      business = BusinessContact.create!(business_name: "Comcast", phone_number: "2125550100", category: "General")
      26.times { Call.create!(business_contact: business, outcome_status: "failed") }
      sign_in(employee)

      get "/call_reviews"
      expect(response.body.scan("Review</a>").size).to eq(25)
      expect(response.body).to include("Next page")

      get "/call_reviews", params: { page: 2 }
      expect(response.body.scan("Review</a>").size).to eq(1)
      expect(response.body).to include("Previous page")
      expect(response.body).not_to include("Next page")
    end

    it "says so when no call needs review" do
      call_to("Verizon", "completed")
      sign_in(employee)

      get "/call_reviews"

      expect(response.body).to include("No calls need review")
    end

    it "sends a regular user home with a not-authorized message" do
      sign_in(customer)

      get "/call_reviews"

      expect(response).to redirect_to("/")
      expect(flash[:alert]).to eq("You are not authorized to view that page")
    end

    it "sends a signed-out visitor to sign in" do
      get "/call_reviews"

      expect(response).to redirect_to("/session/new")
    end
  end

  describe "GET /call_reviews/:id" do
    it "shows the transcript, outcome and business" do
      call = call_to("Comcast", "failed", transcript: "Agent: Hi, I am calling to cancel a subscription.")
      sign_in(employee)

      get "/call_reviews/#{call.id}"

      expect(response.body).to include("Agent: Hi, I am calling to cancel a subscription.", "failed", "Comcast")
    end

    it "says when a call has no transcript" do
      call = call_to("Comcast", "failed", transcript: nil)
      sign_in(employee)

      get "/call_reviews/#{call.id}"

      expect(response.body).to include("No transcript available")
    end

    it "keeps showing the resolution note after the resolver's account is deleted" do
      call = call_to("Delta Airlines", "completed")
      dispute = CallDispute.create!(call: call, user: customer, reason: "Agent booked the wrong date")
      resolver = create_account("Riley", "riley@example.com", role: "employee")
      dispute.resolve(by: resolver, note: "Refunded the call minutes")
      resolver.destroy!
      sign_in(employee)

      get "/call_reviews/#{call.id}"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Resolved by a deleted account: Refunded the call minutes")
    end
  end

  describe "POST /call_reviews/:call_review_id/call_flags" do
    let(:call) { call_to("Comcast", "failed") }

    it "flags a mistake by the signed-in staff member and shows it on the call" do
      sign_in(employee)

      post "/call_reviews/#{call.id}/call_flags",
           params: { call_flag: { category: "Wrong information given", note: "Gave the old account number" } }

      expect(response).to redirect_to("/call_reviews/#{call.id}")
      expect(flash[:notice]).to eq("Mistake flagged")
      flag = call.call_flags.sole
      expect(flag).to have_attributes(category: "Wrong information given",
                                      note: "Gave the old account number",
                                      flagged_by: employee)
      follow_redirect!
      expect(response.body).to include("Wrong information given", "Erin Tester", "Gave the old account number")
    end

    it "shows the error and saves nothing when the category is missing" do
      sign_in(employee)

      post "/call_reviews/#{call.id}/call_flags", params: { call_flag: { category: "", note: "Something went wrong" } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Category can&#39;t be blank")
      expect(call.call_flags.count).to eq(0)
    end

    it "does not let a regular user flag a call" do
      sign_in(customer)

      post "/call_reviews/#{call.id}/call_flags", params: { call_flag: { category: "Wrong information given" } }

      expect(response).to redirect_to("/")
      expect(call.call_flags.count).to eq(0)
    end

    it "sends a signed-out visitor to sign in without flagging" do
      post "/call_reviews/#{call.id}/call_flags", params: { call_flag: { category: "Wrong information given" } }

      expect(response).to redirect_to("/session/new")
      expect(call.call_flags.count).to eq(0)
    end
  end

  describe "PATCH /call_reviews/:call_review_id/call_dispute" do
    let(:call) { call_to("Delta Airlines", "completed") }
    let!(:dispute) { CallDispute.create!(call: call, user: customer, reason: "Agent booked the wrong date") }

    def resolve(note, lock_version: dispute.lock_version)
      patch "/call_reviews/#{call.id}/call_dispute",
            params: { call_dispute: { resolution_note: note, lock_version: lock_version } }
    end

    it "resolves the dispute as the signed-in staff member and drops the call from the queue" do
      sign_in(employee)

      resolve("Rebooked the flight for the correct date")

      expect(response).to redirect_to("/call_reviews/#{call.id}")
      expect(flash[:notice]).to eq("Dispute resolved")
      expect(dispute.reload).to have_attributes(status: "resolved",
                                                resolution_note: "Rebooked the flight for the correct date",
                                                resolved_by: employee)
      follow_redirect!
      expect(response.body).to include("Resolved by Erin Tester")
      get "/call_reviews"
      expect(response.body).not_to include("Delta Airlines")
    end

    it "keeps the dispute open and shows the error when the note is missing" do
      sign_in(employee)

      resolve("")

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Resolution note can&#39;t be blank")
      expect(dispute.reload.status).to eq("open")
    end

    it "refuses a stale submit after someone else resolved the dispute" do
      sign_in(employee)
      loaded_version = dispute.lock_version
      other = create_account("Sam", "sam@example.com", role: "employee")
      CallDispute.find(dispute.id).resolve(by: other, note: "Refunded the call minutes")

      resolve("Rebooked the flight", lock_version: loaded_version)

      expect(response).to redirect_to("/call_reviews/#{call.id}")
      expect(flash[:alert]).to eq("This dispute was already resolved")
      expect(dispute.reload).to have_attributes(resolution_note: "Refunded the call minutes", resolved_by: other)
    end

    it "refuses a stale submit when someone else changed the dispute but left it open" do
      sign_in(employee)
      loaded_version = dispute.lock_version
      CallDispute.find(dispute.id).update!(reason: "Agent booked the wrong date and the wrong airport")

      resolve("Rebooked the flight", lock_version: loaded_version)

      expect(response).to redirect_to("/call_reviews/#{call.id}")
      expect(flash[:alert]).to eq("Someone else changed this dispute. Reload the page and try again.")
      expect(dispute.reload).to have_attributes(status: "open", resolution_note: nil)
    end

    it "answers 400 and keeps the dispute open when the lock version is missing" do
      sign_in(employee)

      patch "/call_reviews/#{call.id}/call_dispute", params: { call_dispute: { resolution_note: "Rebooked" } }

      expect(response).to have_http_status(:bad_request)
      expect(dispute.reload.status).to eq("open")
    end

    it "does not let a regular user resolve a dispute" do
      sign_in(customer)

      resolve("Closing my own dispute")

      expect(response).to redirect_to("/")
      expect(dispute.reload.status).to eq("open")
    end

    it "sends a signed-out visitor to sign in without resolving" do
      resolve("Rebooked the flight")

      expect(response).to redirect_to("/session/new")
      expect(dispute.reload.status).to eq("open")
    end

    it "renders the open dispute form with its lock version" do
      sign_in(employee)

      get "/call_reviews/#{call.id}"

      expect(response.body).to include("Agent booked the wrong date", "Resolve Dispute")
      field = Nokogiri::HTML(response.body).at_css("input[type=hidden][name='call_dispute[lock_version]']")
      expect(field&.[]("value")).to eq(dispute.lock_version.to_s)
    end
  end
end
