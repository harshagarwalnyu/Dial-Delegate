require "rails_helper"

RSpec.describe CallRequest, "with an archived business" do
  let(:user) do
    User.create!(first_name: "Pat", last_name: "Lee", email: "pat@example.com", password: TEST_PASSWORD, role: "user")
  end
  let(:business) do
    BusinessContact.create!(business_name: "Comcast", phone_number: "+18002662278", category: "Telecom")
  end

  it "cannot be created for a business that has been archived" do
    business.update!(archived_at: Time.current)
    call_request = described_class.new(user: user, business: business, task_description: "Lower my bill")

    expect(call_request).not_to be_valid
    expect(call_request.errors.full_messages).to include("Business is no longer available")
  end

  it "cannot be moved to a business that has been archived" do
    call_request = described_class.create!(user: user, task_description: "Lower my bill")
    business.update!(archived_at: Time.current)

    expect(call_request.update(business: business)).to be(false)
  end

  it "stays valid when its business is archived later, so call history is kept" do
    call_request = described_class.create!(user: user, business: business, task_description: "Lower my bill")
    business.update!(archived_at: Time.current)

    expect(call_request.reload).to be_valid
  end

  it "can still be created without a business" do
    expect(described_class.new(user: user, task_description: "Lower my bill")).to be_valid
  end
end

RSpec.describe BusinessContact, ".search" do
  it "leaves out archived businesses, so Service Finder never offers them for a new call" do
    open = described_class.create!(business_name: "Comcast", category: "Internet", phone_number: "8002662278")
    described_class.create!(business_name: "Comcast Business", category: "Internet", phone_number: "8003917150",
                            archived_at: Time.current)

    expect(described_class.search("Comcast", "")).to contain_exactly(open)
  end
end

RSpec.describe BusinessContact, "#remove!" do
  let(:legacy) do
    # Added before the directory required a phone number and category.
    described_class.new(business_name: "Old Cable Co").tap { |business| business.save!(validate: false) }
  end

  it "archives a legacy business with call history even though it has no phone number or category" do
    Call.create!(business_contact_id: legacy.id, outcome_status: "completed")

    expect(legacy.remove!).to eq(:archived)
    expect(legacy.reload).to be_archived
  end

  it "still requires a phone number and category for new businesses" do
    business = described_class.new(business_name: "New Cable Co")

    expect(business).not_to be_valid
    expect(business.errors.attribute_names).to include(:phone_number, :category)
  end

  it "still requires them when staff edit a legacy business" do
    expect(legacy.update(business_name: "Old Cable Company")).to be(false)
    expect(legacy.errors.attribute_names).to include(:phone_number, :category)
  end
end
