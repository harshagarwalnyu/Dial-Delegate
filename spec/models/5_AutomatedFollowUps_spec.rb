require "rails_helper"

RSpec.describe FollowUp do
  let(:user) { User.create!(first_name: "Me", last_name: "Tester", email: "me@example.com", password: TEST_PASSWORD, subscription_tier: "pro") }
  let(:call_request) { CallRequest.create!(user: user, task_description: "Book a dentist appointment", status: "in_progress") }
  let(:failed_call) { call_request.calls.create!(outcome_status: "no_answer", start_time: 1.hour.ago, end_time: 1.hour.ago) }

  def build_follow_up(**attrs)
    FollowUp.new({ call_request: call_request, call: failed_call, scheduled_at: 1.day.from_now, status: "scheduled" }.merge(attrs))
  end

  describe "validations" do
    it "is valid with a call request, call, scheduled time and known status" do
      expect(build_follow_up).to be_valid
    end

    it "is invalid without a call request" do
      follow_up = build_follow_up(call_request: nil)

      expect(follow_up).not_to be_valid
      expect(follow_up.errors[:call_request]).to include("must exist")
    end

    it "is invalid without the call that triggered it" do
      follow_up = build_follow_up(call: nil)

      expect(follow_up).not_to be_valid
      expect(follow_up.errors[:call]).to include("must exist")
    end

    it "is invalid without a scheduled time" do
      follow_up = build_follow_up(scheduled_at: nil)

      expect(follow_up).not_to be_valid
      expect(follow_up.errors[:scheduled_at]).to include("can't be blank")
    end

    it "is invalid with a status that is not a known status" do
      follow_up = build_follow_up(status: "bogus")

      expect(follow_up).not_to be_valid
      expect(follow_up.errors[:status]).to include("is not included in the list")
    end

    it "is invalid when the call already triggered a follow-up" do
      build_follow_up.save!
      duplicate = build_follow_up

      expect(duplicate).not_to be_valid
      expect(duplicate.errors[:call_id]).to include("has already been taken")
    end

    it "is rejected by the database when the call already triggered a follow-up" do
      build_follow_up.save!

      expect { build_follow_up.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
    end
  end

  describe ".schedule" do
    let(:follow_up_date) { Time.zone.parse("2026-11-21 10:00") }

    %w[no_answer voicemail].each do |outcome|
      it "schedules a follow-up at the verified date when a Pro user's attempt ends with #{outcome}" do
        call = call_request.calls.create!(outcome_status: outcome, start_time: 1.hour.ago, end_time: 1.hour.ago)

        FollowUp.schedule(call, follow_up_date)

        expect(call_request.follow_ups).to contain_exactly(
          have_attributes(call: call, scheduled_at: follow_up_date, status: "scheduled")
        )
        expect(call_request.reload.status).to eq("in_progress")
      end
    end

    it "does not schedule a second follow-up from the same attempt" do
      FollowUp.schedule(failed_call, follow_up_date)
      FollowUp.schedule(failed_call, follow_up_date)

      expect(call_request.follow_ups.count).to eq(1)
    end

    it "ignores a failed call that has no call request" do
      call = Call.create!(outcome_status: "no_answer", start_time: 1.hour.ago, end_time: 1.hour.ago)

      expect { FollowUp.schedule(call, follow_up_date) }.not_to raise_error
      expect(FollowUp.count).to eq(0)
    end

    it "does not raise when another run inserts the follow-up for the same attempt first" do
      allow(FollowUp).to receive(:create!).and_raise(ActiveRecord::RecordNotUnique)

      expect { FollowUp.schedule(failed_call, follow_up_date) }.not_to raise_error
    end

    it "marks the request failed instead of scheduling when the last allowed attempt fails" do
      (CallRequest::MAX_ATTEMPTS - 1).times do
        call_request.calls.create!(outcome_status: "no_answer", start_time: 2.hours.ago, end_time: 2.hours.ago)
      end
      last_call = call_request.calls.create!(outcome_status: "no_answer", start_time: 1.hour.ago, end_time: 1.hour.ago)

      FollowUp.schedule(last_call, follow_up_date)

      expect(call_request.follow_ups).to be_empty
      expect(call_request.reload.status).to eq("failed")
    end

    it "does not schedule a follow-up for a Free tier user" do
      user.update!(subscription_tier: "free")

      FollowUp.schedule(failed_call, follow_up_date)

      expect(call_request.follow_ups).to be_empty
    end

    it "does not schedule a follow-up when the attempt connected" do
      call = call_request.calls.create!(outcome_status: "connected", start_time: 1.hour.ago, end_time: 1.hour.ago)

      FollowUp.schedule(call, follow_up_date)

      expect(call_request.follow_ups).to be_empty
    end

    %w[completed cancelled].each do |status|
      it "does not schedule a follow-up when the request is #{status}" do
        call_request.update!(status: status)

        FollowUp.schedule(failed_call, follow_up_date)

        expect(call_request.follow_ups).to be_empty
      end
    end
  end

  describe ".place_due" do
    let(:scheduled_at) { Time.zone.parse("2026-11-21 10:00") }
    let!(:follow_up) { build_follow_up(scheduled_at: scheduled_at).tap(&:save!) }

    def placed_attempts
      call_request.calls.where(outcome_status: nil)
    end

    it "places a call attempt for a follow-up when its scheduled time arrives" do
      FollowUp.place_due(scheduled_at)

      expect(placed_attempts.map(&:start_time)).to eq([ scheduled_at ])
      expect(follow_up.reload.status).to eq("placed")
    end

    it "does not place a follow-up scheduled in the future" do
      FollowUp.place_due(scheduled_at - 1.day)

      expect(placed_attempts).to be_empty
      expect(follow_up.reload.status).to eq("scheduled")
    end

    it "places an overdue follow-up exactly once" do
      FollowUp.place_due(scheduled_at + 3.hours)
      FollowUp.place_due(scheduled_at + 4.hours)

      expect(placed_attempts.count).to eq(1)
      expect(follow_up.reload.status).to eq("placed")
    end

    it "does not place a follow-up that an overlapping run already claimed" do
      # This run loaded the follow-up while it was scheduled; another run placed it since.
      allow(FollowUp).to receive(:due).and_return(FollowUp.where(id: follow_up.id))
      follow_up.update!(status: "placed")

      FollowUp.place_due(scheduled_at)

      expect(placed_attempts).to be_empty
    end

    %w[completed cancelled].each do |status|
      it "does not place a follow-up for a request that was #{status}" do
        call_request.update!(status: status)

        FollowUp.place_due(scheduled_at)

        expect(placed_attempts).to be_empty
        expect(call_request.reload.status).to eq(status)
      end

      it "cancels the follow-up for a request that was #{status} so it is not loaded again" do
        call_request.update!(status: status)

        FollowUp.place_due(scheduled_at)

        expect(follow_up.reload.status).to eq("cancelled")
      end
    end
  end
end
