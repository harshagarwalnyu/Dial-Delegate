require "rails_helper"

RSpec.describe "CallCalendarScheduling" do
  describe ".booking_allowed?" do
    let(:read_scope) { Integration::REQUIRED_SCOPES.fetch("google_calendar") }
    let(:event_scope) { "https://www.googleapis.com/auth/calendar.events" }
    let(:freebusy_scope) { "https://www.googleapis.com/auth/calendar.freebusy" }

    let(:integration) do
      Integration.new(
        provider: "google_calendar",
        status: "connected",
        scopes: [ read_scope, event_scope, freebusy_scope ].join(" ")
      )
    end

    it "allows a connected calendar with both scheduling permissions" do
      expect(CallCalendarScheduling.booking_allowed?(integration)).to be(true)
    end

    it "blocks a read-only calendar" do
      integration.scopes = read_scope

      expect(CallCalendarScheduling.booking_allowed?(integration)).to be(false)
    end

    it "blocks a calendar missing availability permission" do
      integration.scopes = "#{read_scope} #{event_scope}"

      expect(CallCalendarScheduling.booking_allowed?(integration)).to be(false)
    end

    it "blocks a calendar that needs to be reconnected" do
      integration.status = "reconnect_needed"

      expect(CallCalendarScheduling.booking_allowed?(integration)).to be(false)
    end

    it "blocks booking when there is no calendar connection" do
      expect(CallCalendarScheduling.booking_allowed?(nil)).to be(false)
    end
  end
end
