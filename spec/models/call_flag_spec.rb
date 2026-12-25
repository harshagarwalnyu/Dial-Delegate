require "rails_helper"

RSpec.describe CallFlag, type: :model do
  let(:employee) { User.create!(password: TEST_PASSWORD, first_name: "Erin", last_name: "Staff", email: "erin@example.com", role: "employee") }
  let(:call) { Call.create!(outcome_status: "failed") }

  def build_flag(**attrs)
    CallFlag.new({ call: call, flagged_by: employee, category: "Wrong information given" }.merge(attrs))
  end

  it "is valid with a call, the staff member who flagged it and a category" do
    expect(build_flag).to be_valid
  end

  it "does not need a note" do
    expect(build_flag(note: nil)).to be_valid
  end

  it "keeps the note it was given" do
    flag = build_flag(note: "Agent gave the customer's old account number")
    flag.save!

    expect(flag.reload.note).to eq("Agent gave the customer's old account number")
  end

  describe "category" do
    [
      "Wrong information given",
      "Misunderstood the task",
      "Called the wrong business",
      "Rude or unclear speech"
    ].each do |category|
      it "accepts #{category.inspect}" do
        expect(build_flag(category: category)).to be_valid
      end
    end

    it "is required" do
      flag = build_flag(category: "")

      expect(flag).not_to be_valid
      expect(flag.errors.full_messages).to include("Category can't be blank")
    end

    it "rejects a category that is not on the list" do
      flag = build_flag(category: "Too slow")

      expect(flag).not_to be_valid
      expect(flag.errors.full_messages).to include("Category is not included in the list")
    end
  end

  it "requires a call" do
    expect(build_flag(call: nil)).not_to be_valid
  end

  it "requires the staff member who flagged it" do
    expect(build_flag(flagged_by: nil)).not_to be_valid
  end

  it "is listed on its call" do
    flag = build_flag
    flag.save!

    expect(call.call_flags).to contain_exactly(flag)
  end
end
