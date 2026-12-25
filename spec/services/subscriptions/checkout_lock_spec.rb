require "rails_helper"

RSpec.describe Subscriptions::CheckoutLock do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) do
    User.create!(first_name: "Pat", last_name: "Lee", email: "pat@example.com", password: TEST_PASSWORD)
  end

  describe ".hold" do
    it "runs the block and returns its value" do
      expect(described_class.hold(user) { :session }).to eq(:session)
    end

    it "refuses a second checkout for the same user while the first is being set up" do
      described_class.hold(user) do
        expect { described_class.hold(user) { :second } }.to raise_error(described_class::HeldError)
      end
    end

    it "lets other users check out at the same time" do
      other = User.create!(first_name: "Sam", last_name: "Roe", email: "sam@example.com", password: TEST_PASSWORD)

      described_class.hold(user) do
        expect(described_class.hold(other) { :other }).to eq(:other)
      end
    end

    it "releases the lock when the block finishes, even if it raises" do
      expect { described_class.hold(user) { raise StripeClient::UnavailableError } }
        .to raise_error(StripeClient::UnavailableError)

      expect(user.reload).to have_attributes(checkout_locked_until: nil, checkout_lock_token: nil)
      expect(described_class.hold(user) { :again }).to eq(:again)
    end

    it "takes over a lock left behind by a request that died" do
      user.update_columns(checkout_locked_until: 1.second.ago, checkout_lock_token: "dead-request")

      expect(described_class.hold(user) { :recovered }).to eq(:recovered)
    end

    it "claims the lock with one conditional update, so two requests cannot both get it" do
      user.update_columns(checkout_locked_until: 10.seconds.from_now, checkout_lock_token: "other-request")

      expect { described_class.hold(user) { :blocked } }.to raise_error(described_class::HeldError)
    end

    it "does not release a lock that another request took over after this one's lease ran out" do
      described_class.hold(user) do
        travel described_class.duration + 1.second
        user.update_columns(checkout_locked_until: 1.minute.from_now, checkout_lock_token: "other-request")
      end

      expect(user.reload.checkout_lock_token).to eq("other-request")
      expect(user.checkout_locked_until).to be > Time.current
    end
  end

  describe "#renew!" do
    it "extends the lease while the lock is still held" do
      described_class.hold(user) do |lock|
        travel 1.minute
        lock.renew!

        expect(user.reload.checkout_locked_until).to be_within(1.second).of(described_class.duration.from_now)
      end
    end

    it "raises LostError once another request has taken over the lock" do
      described_class.hold(user) do |lock|
        travel described_class.duration + 1.second
        described_class.hold(user) { :other_request_checks_out }

        expect { lock.renew! }.to raise_error(described_class::LostError)
      end
    end

    it "keeps a lock whose lease ran out if no other request claimed it" do
      described_class.hold(user) do |lock|
        travel described_class.duration + 1.second

        expect { lock.renew! }.not_to raise_error
        expect { described_class.hold(user) { :second } }.to raise_error(described_class::HeldError)
      end
    end
  end

  describe ".duration" do
    it "outlasts one Stripe request that waits out every timeout and retry" do
      allow(Stripe).to receive_messages(open_timeout: 30, write_timeout: 30, read_timeout: 80,
                                        max_network_retries: 2, max_network_retry_delay: 5)

      expect(described_class.duration).to eq((3 * (30 + 30 + 80) + 2 * 5).seconds + described_class::MARGIN)
    end

    it "is about two minutes with the app's Stripe timeouts" do
      expect(described_class.duration).to eq(125.seconds)
    end
  end

  context "when two requests for the same user check out at the same moment" do
    # Each thread uses its own database connection, so the user must be
    # committed for both of them to see it.
    self.use_transactional_tests = false

    let(:user) do
      User.create!(first_name: "Pat", last_name: "Lee", email: "race@example.com", password: TEST_PASSWORD,
                   stripe_customer_id: "cus_race")
    end
    let(:client) { StripeClient.new(price_ids: { "pro" => "price_pro_monthly" }) }
    let(:checkout_session) { double("Stripe::Checkout::Session", id: "cs_test_1") }

    after { user.destroy! }

    def check_out(start, loser_done)
      Rails.application.executor.wrap do
        ActiveRecord::Base.connection_pool.with_connection do
          start.wait
          described_class.hold(user) do |lock|
            client.create_checkout_session(
              user: user, plan: "pro", success_url: "https://app.test/success", cancel_url: "https://app.test/cancel",
              before_each_request: -> { lock.renew! }
            )
          end
        rescue described_class::HeldError
          loser_done.count_down
          :held
        end
      end
    end

    it "lets only one of them claim the lock and create a Stripe Checkout session" do
      start = Concurrent::CyclicBarrier.new(2)
      loser_done = Concurrent::CountDownLatch.new(1)
      created = Queue.new

      # The winner stays inside Stripe until the loser has tried, so the two
      # requests really overlap. If both got the lock, both would wait here,
      # time out and create a session each.
      allow(Stripe::Subscription).to receive(:list) do
        loser_done.wait(5)
        double(data: [])
      end
      allow(Stripe::Checkout::Session).to receive(:list).and_return(double(data: []))
      allow(Stripe::Checkout::Session).to receive(:create) do
        created << :session
        checkout_session
      end

      results = Array.new(2) { Thread.new { check_out(start, loser_done) } }.map(&:value)

      expect(results).to contain_exactly(checkout_session, :held)
      expect(created.size).to eq(1)
      expect(user.reload).to have_attributes(checkout_locked_until: nil, checkout_lock_token: nil)
    end
  end
end
