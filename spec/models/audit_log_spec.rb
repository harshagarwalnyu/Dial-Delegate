require "rails_helper"

RSpec.describe AuditLog do
  let(:employee) do
    User.create!(first_name: "Erin", last_name: "Staff", email: "erin@example.com", password: TEST_PASSWORD, role: "employee")
  end

  after { Current.reset }

  def create_business
    BusinessContact.create!(business_name: "Comcast", phone_number: "+18002662278", category: "Telecom")
  end

  describe "validations" do
    it "only accepts create, update and destroy actions" do
      log = described_class.new(action: "export", auditable_type: "BusinessContact", auditable_id: 1)

      expect(log).not_to be_valid
      expect(log.errors[:action]).to include("is not included in the list")
    end

    it "requires the audited record's type and id" do
      log = described_class.new(action: "update")

      expect(log).not_to be_valid
      expect(log.errors.attribute_names).to include(:auditable_type, :auditable_id)
    end

    it "cannot be changed once written" do
      log = described_class.create!(action: "update", auditable_type: "BusinessContact", auditable_id: 1)

      expect { log.update!(action: "destroy") }.to raise_error(ActiveRecord::ReadOnlyRecord)
    end
  end

  describe "auditing business contacts" do
    before do
      Current.user = employee
      Current.ip_address = "203.0.113.7"
      Current.user_agent = "RSpec"
    end

    it "records who created a business, from where, and its values" do
      business = create_business
      log = described_class.last

      expect(log).to have_attributes(
        actor_id: employee.id, actor_role: "employee", action: "create",
        auditable_type: "BusinessContact", auditable_id: business.id,
        ip_address: "203.0.113.7", user_agent: "RSpec"
      )
      expect(log.audited_changes["phone_number"]).to eq([ nil, "+18002662278" ])
    end

    it "records the old and new values of an update, without timestamps" do
      business = create_business

      business.update!(phone_number: "(800) 934-6489")
      log = described_class.where(action: "update").last

      expect(log.audited_changes).to eq("phone_number" => [ "+18002662278", "+18009346489" ])
    end

    it "writes nothing when an update changes nothing" do
      business = create_business

      expect { business.update!(phone_number: "+18002662278") }.not_to change(described_class, :count)
    end

    it "records a deletion with the values that were removed" do
      business = create_business

      business.destroy!
      log = described_class.where(action: "destroy").last

      expect(log.auditable_id).to eq(business.id)
      expect(log.audited_changes["business_name"]).to eq([ "Comcast", nil ])
    end

    it "records changes made outside a request with no actor" do
      Current.reset

      create_business

      expect(described_class.last.actor_id).to be_nil
    end
  end
end
