require "rails_helper"

RSpec.describe User, type: :model do
  def build_user(**attrs)
    User.new({ first_name: "Alice", last_name: "Nguyen", email: "alice@example.com", password: "Password123!" }.merge(attrs))
  end

  describe "role" do
    it "defaults to user" do
      expect(build_user.role).to eq("user")
    end

    %w[user employee admin].each do |role|
      it "accepts #{role}" do
        expect(build_user(role: role)).to be_valid
      end
    end

    it "rejects a role that does not exist" do
      user = build_user(role: "superuser")

      expect(user).not_to be_valid
      expect(user.errors.full_messages).to include("Role is not included in the list")
    end

    it "rejects a blank role" do
      expect(build_user(role: nil)).not_to be_valid
    end
  end

  describe "status" do
    it "defaults to active" do
      expect(build_user.status).to eq("active")
    end

    it "accepts suspended" do
      expect(build_user(status: "suspended")).to be_valid
    end

    it "rejects a status that does not exist" do
      user = build_user(status: "banned")

      expect(user).not_to be_valid
      expect(user.errors.full_messages).to include("Status is not included in the list")
    end
  end

  describe "removing an administrator" do
    let!(:admin) { User.create!(password: "Password123!", first_name: "Ada", last_name: "Admin", email: "ada@example.com", role: "admin") }

    it "refuses to demote the last administrator" do
      expect(admin.update(role: "user")).to be(false)
      expect(admin.errors.full_messages).to include("You cannot remove the last administrator")
      expect(admin.reload.role).to eq("admin")
    end

    it "allows demoting an administrator when another one remains" do
      User.create!(password: "Password123!", first_name: "Second", last_name: "Admin", email: "second@example.com", role: "admin")

      expect(admin.update(role: "employee")).to be(true)
      expect(admin.reload.role).to eq("employee")
    end

    it "does not block other changes to the last administrator" do
      expect(admin.update(first_name: "Adaline")).to be(true)
    end

    it "does not count a suspended administrator as one that remains" do
      User.create!(password: "Password123!", first_name: "Sus", last_name: "Admin", email: "sus@example.com",
                   role: "admin", status: "suspended")

      expect(admin.update(role: "user")).to be(false)
      expect(admin.reload.role).to eq("admin")
    end

    it "refuses to suspend the last active administrator" do
      expect(admin.update(status: "suspended")).to be(false)
      expect(admin.errors.full_messages).to include("You cannot remove the last administrator")
    end

    it "refuses to delete the last active administrator" do
      expect(admin.destroy).to be(false)
      expect(admin.errors.full_messages).to include("You cannot remove the last administrator")
      expect(User.exists?(admin.id)).to be(true)
    end

    it "allows deleting an administrator when another active one remains" do
      User.create!(password: "Password123!", first_name: "Second", last_name: "Admin", email: "second@example.com",
                   role: "admin")

      expect(admin.destroy).to be_truthy
    end
  end

  describe "#full_name" do
    it "joins first and last name" do
      expect(build_user.full_name).to eq("Alice Nguyen")
    end
  end

  describe ".search" do
    let!(:alice) { User.create!(password: "Password123!", first_name: "Alice", last_name: "Nguyen", email: "alice@example.com") }
    let!(:bob) { User.create!(password: "Password123!", first_name: "Bob", last_name: "Martinez", email: "bob@example.com") }
    let!(:carla) { User.create!(password: "Password123!", first_name: "Carla", last_name: "Singh", email: "carla@example.com") }

    it "matches part of a first name, ignoring case" do
      expect(User.search("ALI")).to contain_exactly(alice)
    end

    it "matches part of a last name" do
      expect(User.search("mart")).to contain_exactly(bob)
    end

    it "matches part of an email" do
      expect(User.search("carla@")).to contain_exactly(carla)
    end

    it "returns every user for a blank query" do
      expect(User.search("  ")).to contain_exactly(alice, bob, carla)
    end

    it "returns no users when nothing matches" do
      expect(User.search("zzz-no-such-person")).to be_empty
    end

    it "treats % and _ as plain characters, not wildcards" do
      expect(User.search("%")).to be_empty
      expect(User.search("_")).to be_empty
    end
  end

  describe "password" do
    it "refuses a password shorter than 8 characters" do
      user = build_user(password: "short12")

      expect(user).not_to be_valid
      expect(user.errors[:password]).to include("is too short (minimum is 8 characters)")
    end

    it "accepts an 8 character password" do
      expect(build_user(password: "eight888")).to be_valid
    end

    it "does not ask for the password again when other details change" do
      user = build_user
      user.save!

      expect(User.find(user.id).update(first_name: "Dina")).to be(true)
    end
  end

  describe "email" do
    it "is unique in the database, not only in the validation" do
      build_user.save!
      now = Time.current

      expect {
        User.insert_all!([ { first_name: "Dup", last_name: "Tester", email: "alice@example.com",
                            password_digest: "x", created_at: now, updated_at: now } ])
      }.to raise_error(ActiveRecord::RecordNotUnique)
    end
  end
end
