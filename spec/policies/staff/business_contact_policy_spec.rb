require "rails_helper"

RSpec.describe Staff::BusinessContactPolicy do
  let(:business) { BusinessContact.new }
  let(:actions) { %i[index? new? create? edit? update? destroy?] }

  def account(role)
    User.new(first_name: "Pat", last_name: "Lee", email: "#{role}@example.com", role: role)
  end

  it "lets employees manage the directory" do
    policy = described_class.new(account("employee"), business)

    actions.each { |action| expect(policy.public_send(action)).to be(true), "expected #{action} to be allowed" }
  end

  it "lets platform administrators manage the directory" do
    policy = described_class.new(account("admin"), business)

    actions.each { |action| expect(policy.public_send(action)).to be(true), "expected #{action} to be allowed" }
  end

  it "does not let regular users change the directory" do
    policy = described_class.new(account("user"), business)

    actions.each { |action| expect(policy.public_send(action)).to be(false), "expected #{action} to be refused" }
  end

  it "refuses accounts with no role" do
    expect(described_class.new(account(nil), business).index?).to be(false)
  end

  it "refuses visitors who are not signed in" do
    expect(described_class.new(nil, business).destroy?).to be(false)
  end
end
