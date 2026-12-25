require "rails_helper"

RSpec.describe "Sign-in rate limit", type: :request do
  let(:user) do
    User.create!(first_name: "Test", last_name: "User", email: "test@example.com", password: TEST_PASSWORD)
  end

  # The test environment uses a null cache, so count attempts in a real store for this spec.
  before do
    memory = ActiveSupport::Cache::MemoryStore.new
    allow(SessionsController.cache_store).to receive(:increment) { |*args, **opts| memory.increment(*args, **opts) }
  end

  it "stops accepting attempts after 10 tries in a few minutes, even with the right password" do
    10.times { post session_path, params: { email: user.email, password: "wrong-guess" } }

    post session_path, params: { email: user.email, password: TEST_PASSWORD }

    expect(response).to redirect_to(new_session_path)
    expect(flash[:alert]).to eq("Too many sign-in attempts. Try again in a few minutes.")
    expect(session[:user_id]).to be_nil
  end

  it "still lets a user sign in within the limit" do
    3.times { post session_path, params: { email: user.email, password: "wrong-guess" } }

    post session_path, params: { email: user.email, password: TEST_PASSWORD }

    expect(session[:user_id]).to eq(user.id)
  end
end
