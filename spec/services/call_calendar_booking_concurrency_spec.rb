require "rails_helper"

RSpec.describe "Concurrent calendar booking", type: :model do
  self.use_transactional_tests = false

  it "creates one event when two requests compete for the same calendar slot" do
    owner = User.create!(
      first_name: "Calendar",
      last_name: "Owner",
      email: "concurrent-booking@example.com",
      password: TEST_PASSWORD
    )
    requests = [ "First request", "Second request" ].map do |description|
      owner.call_requests.create!(task_description: description)
    end
    slot = 1.day.from_now.change(usec: 0)
    events = Queue.new
    ready = Queue.new
    start = Queue.new

    calendar = double("calendar with delayed availability updates", busy_between: [])
    allow(calendar).to receive(:create_event) do |**event|
      events << event
      "event-#{event.fetch(:title)}"
    end

    workers = requests.map do |call_request|
      Thread.new(call_request.id) do |request_id|
        ActiveRecord::Base.connection_pool.with_connection do
          competing_request = CallRequest.find(request_id)
          ready << true
          start.pop

          CallCalendarScheduling.book!(competing_request, calendar: calendar, starts_at: slot)
          :booked
        end
      rescue CallCalendarScheduling::SlotUnavailable
        :unavailable
      end
    end

    requests.size.times { ready.pop(timeout: 10) || raise("Booking worker did not start") }
    requests.size.times { start << true }

    expect(workers.map { |worker| worker.join(10)&.value }).to contain_exactly(:booked, :unavailable)
    expect(events.size).to eq(1)
    expect(requests.map { |call_request| call_request.reload.scheduled_time }).to contain_exactly(slot, nil)
  ensure
    workers&.each { |worker| worker.kill.join if worker.alive? }
    owner&.destroy!
  end
end
