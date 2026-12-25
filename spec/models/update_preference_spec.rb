require "rails_helper"

RSpec.describe UpdatePreference, type: :model do
  it "rejects an unsupported recap frequency" do
    preference = described_class.new(user: User.new, recap_frequency: "hourly")

    expect(preference).not_to be_valid
    expect(preference.errors[:recap_frequency]).to be_present
  end
  it "removes the user's preferences and inbox entries when the user is deleted" do
    user = User.create!(
      first_name: "Updates",
      last_name: "Tester",
      email: "updates-delete@example.com",
      password: "Password123!"
    )
    preference = UpdatePreference.create!(user: user)
    update = UserUpdate.create!(
      user: user,
      title: "Book a table — Completed",
      deduplication_key: "call:1"
    )

    user.destroy!

    expect(UpdatePreference.exists?(preference.id)).to be(false)
    expect(UserUpdate.exists?(update.id)).to be(false)
  end
end
