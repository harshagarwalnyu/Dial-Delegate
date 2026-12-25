require "rails_helper"

RSpec.describe "User role management", type: :request do
  def create_account(first_name, email, role: "user", status: "active")
    User.create!(first_name: first_name, last_name: "Tester", email: email, role: role, status: status,
                 password: TEST_PASSWORD)
  end

  def sign_in(user)
    post "/session", params: { email: user.email, password: TEST_PASSWORD }
  end

  let!(:admin) { create_account("Ada", "ada@example.com", role: "admin") }
  let!(:alice) { create_account("Alice", "alice@example.com") }
  let!(:bob) { create_account("Bob", "bob@example.com") }

  describe "GET /admin/users" do
    it "lists every account with its role and status for an admin" do
      sign_in(admin)

      get "/admin/users"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("alice@example.com", "bob@example.com", "User", "Active")
    end

    it "shows 25 accounts per page and keeps the search on the next page" do
      24.times { |i| create_account("Zed#{i}", "zed#{i}@example.com") }
      sign_in(admin)

      get "/admin/users"
      expect(response.body.scan("<tr>").size).to eq(26) # header row + 25 accounts
      expect(response.body).to include("Next page")

      get "/admin/users", params: { page: 2 }
      expect(response.body.scan("<tr>").size).to eq(3)
      expect(response.body).to include("Previous page")
      expect(response.body).not_to include("Next page")

      get "/admin/users", params: { q: "example" }
      expect(response.body).to include("page=2&amp;q=example")
    end

    it "filters by part of a name or email" do
      sign_in(admin)

      get "/admin/users", params: { q: "ali" }

      expect(response.body).to include("alice@example.com")
      expect(response.body).not_to include("bob@example.com")
    end

    it "shows an empty state when nothing matches" do
      sign_in(admin)

      get "/admin/users", params: { q: "zzz-no-such-person" }

      expect(response.body).to include("No users match")
    end

    it "sends an employee home with a not-authorized message" do
      sign_in(create_account("Erin", "erin@example.com", role: "employee"))

      get "/admin/users"

      expect(response).to redirect_to("/")
      expect(flash[:alert]).to eq("You are not authorized to view that page")
    end

    it "sends a signed-out visitor to sign in" do
      get "/admin/users"

      expect(response).to redirect_to("/session/new")
    end
  end

  describe "GET /admin/users/:id" do
    it "shows the manage page with a role form" do
      sign_in(admin)

      get "/admin/users/#{bob.id}"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("bob@example.com", "Update Role")
    end
  end

  describe "PATCH /admin/users/:id" do
    it "changes the role and confirms it" do
      sign_in(admin)

      patch "/admin/users/#{bob.id}", params: { user: { role: "employee" } }

      expect(response).to redirect_to("/admin/users/#{bob.id}")
      expect(flash[:notice]).to eq("Role updated")
      expect(bob.reload.role).to eq("employee")
    end

    it "rejects a role that does not exist" do
      sign_in(admin)

      patch "/admin/users/#{bob.id}", params: { user: { role: "superuser" } }

      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).to include("Role is not included in the list")
      expect(bob.reload.role).to eq("user")
    end

    it "will not let the last administrator demote themselves" do
      sign_in(admin)

      patch "/admin/users/#{admin.id}", params: { user: { role: "user" } }

      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).to include("You cannot remove the last administrator")
      expect(admin.reload.role).to eq("admin")
      expect(response.body).to include("· Admin ·")
      expect(Nokogiri::HTML(response.body).at_css("select option[selected]")&.[]("value")).to eq("admin")
    end

    it "shows the error instead of crashing when the role is missing" do
      sign_in(admin)

      patch "/admin/users/#{bob.id}", params: { user: { first_name: "Robert" } }

      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).to include("Role is not included in the list", "· User ·")
      expect(bob.reload.role).to eq("user")
    end

    it "does not let an employee change roles" do
      sign_in(create_account("Erin", "erin@example.com", role: "employee"))

      patch "/admin/users/#{bob.id}", params: { user: { role: "admin" } }

      expect(response).to redirect_to("/")
      expect(bob.reload.role).to eq("user")
    end
  end

  describe "suspending and reactivating" do
    it "suspends an account" do
      sign_in(admin)

      patch "/admin/users/#{alice.id}/suspend"

      expect(response).to redirect_to("/admin/users/#{alice.id}")
      expect(flash[:notice]).to eq("Account suspended")
      expect(alice.reload.status).to eq("suspended")
    end

    it "reactivates a suspended account" do
      suspended = create_account("Dev", "dev@example.com", status: "suspended")
      sign_in(admin)

      patch "/admin/users/#{suspended.id}/reactivate"

      expect(flash[:notice]).to eq("Account reactivated")
      expect(suspended.reload.status).to eq("active")
    end

    it "will not let an admin suspend themselves" do
      sign_in(admin)

      patch "/admin/users/#{admin.id}/suspend"

      expect(admin.reload.status).to eq("active")
    end
  end

  describe "DELETE /admin/users/:id" do
    it "deletes the account when the typed email matches" do
      sign_in(admin)

      delete "/admin/users/#{bob.id}", params: { confirm_email: "bob@example.com" }

      expect(response).to redirect_to("/admin/users")
      expect(flash[:notice]).to eq("Account deleted")
      expect(User.exists?(bob.id)).to be(false)
    end

    it "keeps the account when the typed email does not match" do
      sign_in(admin)

      delete "/admin/users/#{bob.id}", params: { confirm_email: "alice@example.com" }

      expect(flash[:alert]).to eq("Confirmation does not match")
      expect(User.exists?(bob.id)).to be(true)
    end

    it "refuses to delete an account that filed a call dispute and suggests suspending it" do
      CallDispute.create!(call: Call.create!(outcome_status: "failed"), user: bob, reason: "Wrong date booked")
      sign_in(admin)

      delete "/admin/users/#{bob.id}", params: { confirm_email: "bob@example.com" }

      expect(response).to redirect_to("/admin/users/#{bob.id}")
      expect(flash[:alert]).to eq("This account has call review history. Suspend it instead.")
      expect(User.exists?(bob.id)).to be(true)
    end

    it "refuses to delete a staff account that flagged a call" do
      employee = create_account("Erin", "erin@example.com", role: "employee")
      CallFlag.create!(call: Call.create!(outcome_status: "failed"), flagged_by: employee,
                       category: CallFlag::CATEGORIES.first)
      sign_in(admin)

      delete "/admin/users/#{employee.id}", params: { confirm_email: "erin@example.com" }

      expect(flash[:alert]).to eq("This account has call review history. Suspend it instead.")
      expect(User.exists?(employee.id)).to be(true)
    end

    it "deletes a staff account that only resolved disputes and keeps the disputes" do
      employee = create_account("Erin", "erin@example.com", role: "employee")
      dispute = CallDispute.create!(call: Call.create!(outcome_status: "failed"), user: alice, reason: "Wrong date",
                                    status: "resolved", resolution_note: "Rebooked", resolved_by: employee)
      sign_in(admin)

      delete "/admin/users/#{employee.id}", params: { confirm_email: "erin@example.com" }

      expect(flash[:notice]).to eq("Account deleted")
      expect(dispute.reload.resolved_by).to be_nil
    end

    it "will not let an admin delete themselves" do
      sign_in(admin)

      delete "/admin/users/#{admin.id}", params: { confirm_email: "ada@example.com" }

      expect(User.exists?(admin.id)).to be(true)
    end
  end

  describe "own manage page" do
    it "offers no suspend or delete buttons" do
      sign_in(admin)

      get "/admin/users/#{admin.id}"

      expect(response.body).not_to include("Suspend", "Delete Account")
    end
  end

  describe "signing in with a suspended account" do
    it "is refused with a suspended message" do
      suspended = create_account("Dev", "dev@example.com", status: "suspended")

      post "/session", params: { email: suspended.email, password: TEST_PASSWORD }

      expect(response).to redirect_to("/session/new")
      expect(flash[:alert]).to eq("Your account is suspended")
      expect(session[:user_id]).to be_nil
    end

    it "ends a session that was already open when the account gets suspended" do
      sign_in(alice)
      alice.update!(status: "suspended")

      get "/account/edit"

      expect(response).to redirect_to("/session/new")
      expect(flash[:alert]).to eq("Your account is suspended")
      expect(session[:user_id]).to be_nil
    end
  end
end
