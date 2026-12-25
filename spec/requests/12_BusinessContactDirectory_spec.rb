require "rails_helper"

RSpec.describe "Business Contact Directory Management", type: :request do
  let(:employee) { create_account("employee") }
  let(:regular_user) { create_account("user") }
  let!(:comcast) do
    BusinessContact.create!(
      business_name: "Comcast", phone_number: "+18002662278", category: "Telecom", location: "New York, NY",
      avg_hold_time: 540, last_called_at: Time.zone.local(2026, 11, 20, 15, 30)
    )
  end
  let(:valid_params) do
    { business_contact: { business_name: "Con Edison", phone_number: "(800) 752-6633", category: "Utilities", location: "New York, NY" } }
  end

  def create_account(role)
    User.create!(first_name: role.capitalize, last_name: "Tester", email: "#{role}@example.com",
                 password: TEST_PASSWORD, role: role)
  end

  def sign_in(account)
    post session_path, params: { email: account.email, password: TEST_PASSWORD }
  end

  def expect_not_authorized
    expect(response).to redirect_to(root_path)
    expect(flash[:alert]).to eq("You are not authorized to view that page")
  end

  describe "access" do
    it "sends a signed-out visitor to the sign-in page" do
      get staff_business_contacts_path

      expect(response).to redirect_to(new_session_path)
    end

    it "turns a regular user away from the directory" do
      sign_in(regular_user)

      get staff_business_contacts_path

      expect_not_authorized
    end

    it "does not let a regular user create a business" do
      sign_in(regular_user)

      expect { post staff_business_contacts_path, params: valid_params }.not_to change(BusinessContact, :count)
      expect_not_authorized
    end

    it "does not let a regular user change a business" do
      sign_in(regular_user)

      patch staff_business_contact_path(comcast), params: { business_contact: { business_name: "Hacked" } }

      expect_not_authorized
      expect(comcast.reload.business_name).to eq("Comcast")
    end

    it "does not let a regular user delete a business with a direct request" do
      sign_in(regular_user)

      expect { delete staff_business_contact_path(comcast) }.not_to change(BusinessContact, :count)
      expect_not_authorized
    end
  end

  context "when signed in as an employee" do
    before { sign_in(employee) }

    describe "GET /staff/business_contacts" do
      it "lists active businesses with formatted phone numbers and call statistics" do
        get staff_business_contacts_path

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("data-business-directory", "Comcast", "(800) 266-2278", "Telecom", "New York, NY")
        expect(response.body).to include("9 min", "November 20, 2026")
      end

      it "leaves out archived businesses" do
        comcast.update!(archived_at: Time.current)

        get staff_business_contacts_path

        expect(response.body).not_to include("Comcast")
      end
    end

    describe "POST /staff/business_contacts" do
      it "saves the business with its phone number in E.164 format" do
        expect { post staff_business_contacts_path, params: valid_params }.to change(BusinessContact, :count).by(1)

        expect(response).to redirect_to(staff_business_contacts_path)
        expect(flash[:notice]).to eq("Business contact was successfully created.")
        expect(BusinessContact.find_by!(business_name: "Con Edison").phone_number).to eq("+18007526633")
      end

      it "re-renders the form with the error and saves nothing when details are invalid" do
        invalid = valid_params.deep_merge(business_contact: { phone_number: "12345" })

        expect { post staff_business_contacts_path, params: invalid }.not_to change(BusinessContact, :count)
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("Phone number is not a valid US phone number")
      end

      it "ignores call statistics sent with the form" do
        post staff_business_contacts_path, params: valid_params.deep_merge(business_contact: { avg_hold_time: 1 })

        expect(BusinessContact.find_by!(business_name: "Con Edison").avg_hold_time).to be_nil
      end
    end

    describe "GET /staff/business_contacts/:id/edit" do
      it "shows the editable fields but not the call statistics" do
        get edit_staff_business_contact_path(comcast)

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("Business name", "Phone number", "Category", "Location")
        expect(response.body).not_to include('name="business_contact[avg_hold_time]"')
        expect(response.body).not_to include('name="business_contact[last_called_at]"')
      end
    end

    describe "PATCH /staff/business_contacts/:id" do
      it "updates the business" do
        patch staff_business_contact_path(comcast), params: { business_contact: { phone_number: "(800) 934-6489" } }

        expect(response).to redirect_to(staff_business_contacts_path)
        expect(flash[:notice]).to eq("Business contact was successfully updated.")
        expect(comcast.reload.phone_number).to eq("+18009346489")
      end

      it "records the change, the employee and their role in the audit log" do
        patch staff_business_contact_path(comcast), params: { business_contact: { phone_number: "(800) 934-6489" } }

        log = AuditLog.where(auditable_type: "BusinessContact", auditable_id: comcast.id, action: "update").last
        expect(log).to have_attributes(actor_id: employee.id, actor_role: "employee", ip_address: "127.0.0.1")
        expect(log.audited_changes["phone_number"]).to eq([ "+18002662278", "+18009346489" ])
      end

      it "keeps the saved name when the new name is blank" do
        patch staff_business_contact_path(comcast), params: { business_contact: { business_name: "" } }

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("Business name can&#39;t be blank")
        expect(comcast.reload.business_name).to eq("Comcast")
      end

      it "leaves the call statistics unchanged" do
        patch staff_business_contact_path(comcast),
              params: { business_contact: { category: "Internet and cable", avg_hold_time: 1, last_called_at: "2020-01-01" } }

        comcast.reload
        expect(comcast.category).to eq("Internet and cable")
        expect(comcast.avg_hold_time).to eq(540)
        expect(comcast.last_called_at.to_date).to eq(Date.new(2026, 11, 20))
      end
    end

    describe "the Delete button" do
      def delete_prompt_for(business)
        get staff_business_contacts_path
        form = Nokogiri::HTML(response.body).at_css("form[action='#{staff_business_contact_path(business)}']")
        form["onsubmit"]
      end

      it "asks staff to confirm removal and names the business" do
        expect(delete_prompt_for(comcast)).to eq('return confirm("Remove Comcast from the business directory?")')
      end

      it "keeps quotes in a business name from breaking out of the prompt" do
        plumber = BusinessContact.create!(business_name: 'Bob "The Plumber"', phone_number: "+12125550123", category: "Home")

        expect(delete_prompt_for(plumber)).to eq('return confirm("Remove Bob \\"The Plumber\\" from the business directory?")')
      end
    end

    describe "DELETE /staff/business_contacts/:id" do
      it "deletes a business that was never called" do
        expect { delete staff_business_contact_path(comcast) }.to change(BusinessContact, :count).by(-1)

        expect(response).to redirect_to(staff_business_contacts_path)
        expect(flash[:notice]).to eq("Business contact was successfully deleted.")
      end

      it "archives a business with call history instead of deleting it" do
        call = Call.create!(business_contact_id: comcast.id, outcome_status: "completed")

        expect { delete staff_business_contact_path(comcast) }.not_to change(BusinessContact, :count)

        expect(flash[:notice]).to eq("Comcast has call history, so it was archived instead of deleted.")
        expect(comcast.reload.archived_at).to be_present
        expect(call.reload.business_contact_id).to eq(comcast.id)
      end

      it "archives a legacy business with call history that has no phone number or category" do
        # Added before the directory required these fields, so it is saved without validation.
        legacy = BusinessContact.new(business_name: "Old Cable Co").tap { |business| business.save!(validate: false) }
        Call.create!(business_contact_id: legacy.id, outcome_status: "completed")

        expect { delete staff_business_contact_path(legacy) }.to change(AuditLog, :count).by(1)

        expect(flash[:notice]).to eq("Old Cable Co has call history, so it was archived instead of deleted.")
        expect(legacy.reload.archived_at).to be_present
        expect(AuditLog.last.audited_changes.keys).to eq([ "archived_at" ])
      end
    end
  end

  it "lets a platform administrator open the directory" do
    sign_in(create_account("admin"))

    get staff_business_contacts_path

    expect(response).to have_http_status(:ok)
  end

  describe "archived businesses outside the staff directory" do
    before do
      BusinessContact.create!(business_name: "Old Gym", phone_number: "+12125550100", category: "Fitness", archived_at: 1.day.ago)
      sign_in(regular_user)
    end

    it "are not offered on the new call request form" do
      get new_call_request_path

      expect(response.body).to include("Comcast")
      expect(response.body).not_to include("Old Gym")
    end

    it "cannot be picked for a new call request after the form was loaded" do
      old_gym = BusinessContact.find_by!(business_name: "Old Gym")
      params = { call_request: { task_description: "Cancel my membership", business_id: old_gym.id } }

      expect { post call_requests_path, params: params }.not_to change(CallRequest, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Business is no longer available")
    end

    it "stay linked to existing call requests, which can still be updated" do
      call_request = CallRequest.create!(user: regular_user, business: comcast, task_description: "Lower my bill")
      comcast.update!(archived_at: Time.current)

      patch call_request_path(call_request), params: { call_request: { task_description: "Lower my bill by $10" } }

      expect(response).to redirect_to(call_request_path(call_request))
      expect(call_request.reload.business_id).to eq(comcast.id)
    end

    it "are not listed among the available providers" do
      get business_contacts_path

      expect(response.body).to include("Comcast")
      expect(response.body).not_to include("Old Gym")
    end
  end
end
