require "rails_helper"

RSpec.describe BusinessContact do
  def build_business(**attributes)
    described_class.new(
      business_name: "Con Edison", phone_number: "(800) 752-6633", category: "Utilities", location: "New York, NY",
      **attributes
    )
  end

  describe "validations" do
    it "is valid with a name, a US phone number and a category" do
      expect(build_business).to be_valid
    end

    it "requires a business name" do
      business = build_business(business_name: "")

      expect(business).not_to be_valid
      expect(business.errors.full_messages).to include("Business name can't be blank")
    end

    it "requires a category" do
      business = build_business(category: " ")

      expect(business).not_to be_valid
      expect(business.errors.full_messages).to include("Category can't be blank")
    end

    it "rejects a phone number that is not a US number" do
      business = build_business(phone_number: "12345")

      expect(business).not_to be_valid
      expect(business.errors.full_messages).to include("Phone number is not a valid US phone number")
    end

    it "rejects an 11-digit number that does not start with the US country code" do
      expect(build_business(phone_number: "28007526633")).not_to be_valid
    end

    it "requires a phone number" do
      expect(build_business(phone_number: "")).not_to be_valid
    end

    it "does not require a location" do
      expect(build_business(location: nil)).to be_valid
    end
  end

  describe "phone number normalization" do
    it "stores US numbers in E.164 format however they were typed" do
      [ "(800) 752-6633", "800.752.6633", "800-752-6633", "1 800 752 6633", "+1 800 752 6633" ].each do |typed|
        expect(build_business(phone_number: typed).phone_number).to eq("+18007526633")
      end
    end

    it "shows the stored number in US format" do
      expect(build_business.formatted_phone_number).to eq("(800) 752-6633")
    end
  end

  describe "duplicate phone numbers" do
    before { build_business.save! }

    it "names the business that already uses the number, however it was written" do
      duplicate = build_business(business_name: "ConEd", phone_number: "800.752.6633")

      expect(duplicate).not_to be_valid
      expect(duplicate.errors.full_messages).to include("Phone number is already used by Con Edison")
    end

    it "lets a business keep its own number when it is edited" do
      business = described_class.find_by!(business_name: "Con Edison")

      expect(business.update(category: "Energy")).to be(true)
    end

    it "frees the number once the business that used it is archived" do
      described_class.find_by!(business_name: "Con Edison").update!(archived_at: Time.current)

      expect(build_business(business_name: "ConEd")).to be_valid
    end
  end

  describe ".active" do
    it "leaves out archived businesses" do
      active = build_business.tap(&:save!)
      build_business(business_name: "Old Gym", phone_number: "(212) 555-0100", archived_at: 1.day.ago).save!

      expect(described_class.active).to contain_exactly(active)
    end
  end

  describe "#archived?" do
    it "is true once the business has an archived date" do
      expect(build_business(archived_at: Time.current)).to be_archived
      expect(build_business).not_to be_archived
    end
  end

  describe "#call_history?" do
    let(:business) { build_business.tap(&:save!) }
    let(:user) do
      User.create!(first_name: "Pat", last_name: "Lee", email: "pat@example.com", password: TEST_PASSWORD)
    end

    it "is false for a business that was never called or requested" do
      expect(business.call_history?).to be(false)
    end

    it "is true once a call request names the business" do
      CallRequest.create!(user: user, business: business, task_description: "Ask about my bill")

      expect(business.call_history?).to be(true)
    end

    it "is true once a call was placed to the business" do
      Call.create!(business_contact_id: business.id, outcome_status: "completed")

      expect(business.call_history?).to be(true)
    end
  end

  describe "#remove!" do
    let!(:business) { build_business.tap(&:save!) }

    it "deletes a business with no call history" do
      expect(business.remove!).to eq(:deleted)
      expect(described_class.exists?(business.id)).to be(false)
    end

    it "archives a business that has been called" do
      Call.create!(business_contact_id: business.id, outcome_status: "completed")

      expect(business.remove!).to eq(:archived)
      expect(business.reload.archived_at).to be_present
    end
  end
end
