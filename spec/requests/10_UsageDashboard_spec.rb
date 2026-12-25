require "rails_helper"

RSpec.describe "Usage Dashboard", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) do
    User.create!(
      first_name: "Pat", last_name: "Lee", email: "pat@example.com",
      password: TEST_PASSWORD, subscription_tier: "free"
    )
  end

  around { |example| travel_to(Time.zone.local(2026, 11, 26, 12)) { example.run } }

  def sign_in(account)
    post session_path, params: { email: account.email, password: TEST_PASSWORD }
  end

  def use(call_requests: 0, call_minutes: 0, period_start: Date.new(2026, 11, 1))
    call_requests.times do
      UsageRecord.create!(user: user, metric: "call_request", quantity: 1, billing_period_start: period_start)
    end
    UsageRecord.create!(user: user, metric: "call_minutes", quantity: call_minutes, billing_period_start: period_start)
  end

  def body_text
    Nokogiri::HTML(response.body).text.squish
  end

  describe "GET /usage" do
    it "sends a signed-out visitor to the sign-in page" do
      get usage_path

      expect(response).to redirect_to(new_session_path)
    end

    context "when signed in" do
      before { sign_in(user) }

      it "shows calls and minutes used and remaining against the Free limits" do
        use(call_requests: 2, call_minutes: 12)

        get usage_path

        expect(response).to have_http_status(:ok)
        expect(body_text).to include("2 of 5 call requests used", "12 of 30 call minutes used")
        expect(body_text).to include("3 call requests remaining", "18 call minutes remaining")
      end

      it "shows the calendar-month billing period and when usage resets" do
        get usage_path

        expect(body_text).to include("Billing period: November 1, 2026 to November 30, 2026")
        expect(body_text).to include("Usage resets on December 1, 2026")
      end

      it "shows an empty state instead of a breakdown when no calls were placed" do
        get usage_path

        expect(body_text).to include("0 of 5 call requests used")
        expect(body_text).to include("You have not placed any calls this billing period")
        expect(response.body).not_to include("data-usage-breakdown")
      end

      it "draws each meter as a progress bar capped at 100%" do
        use(call_requests: 4, call_minutes: 32)

        get usage_path

        expect(response.body).to match(/data-usage-meter="call_requests"[^>]*role="progressbar"[^>]*aria-valuenow="80"/)
        expect(response.body).to match(/data-usage-meter="call_minutes"[^>]*aria-valuenow="100"/)
        expect(body_text).to include("0 call minutes remaining")
      end

      it "warns when 80% of a limit is used" do
        use(call_requests: 4, call_minutes: 10)

        get usage_path

        expect(body_text).to include("You have used 80% of your monthly call requests")
        expect(body_text).not_to include("You have used 33% of your monthly call minutes")
      end

      it "tells a Free user at the limit and links to the upgrade" do
        use(call_requests: 5, call_minutes: 14)

        get usage_path

        expect(body_text).to include("You have reached your monthly call request limit")
        expect(response.body).to include(%(href="#{subscription_path}"))
        expect(body_text).to include("Upgrade to Pro")
      end

      it "lists the calls that used this period's minutes" do
        business = BusinessContact.create!(business_name: "Con Edison", phone_number: "+18007526633", category: "Utilities")
        request = CallRequest.create!(user: user, business: business, task_description: "Ask about my bill")
        call = Call.create!(call_request: request, business_contact: business, start_time: Time.zone.local(2026, 11, 3, 10), duration: 245)
        UsageRecorder.record_call_request(request)
        UsageRecorder.record_call_minutes(call)

        get usage_path

        breakdown = Nokogiri::HTML(response.body).at_css("[data-usage-breakdown]").text.squish
        expect(breakdown).to include("Con Edison", "November 3, 2026", "5 min")
      end
    end

    context "when signed in as a Pro user at the limit" do
      it "shows the limit message without an upgrade link" do
        user.update!(subscription_tier: "pro")
        use(call_requests: 100, call_minutes: 420)
        sign_in(user)

        get usage_path

        expect(body_text).to include("100 of 100 call requests used")
        expect(body_text).to include("You have reached your monthly call request limit")
        expect(body_text).not_to include("Upgrade to Pro")
      end
    end
  end

  describe "POST /call_requests" do
    let(:params) { { call_request: { task_description: "Call Con Edison and ask why my bill doubled" } } }

    before { sign_in(user) }

    it "creates the call request and records one call request of usage" do
      expect { post call_requests_path, params: params }
        .to change(CallRequest, :count).by(1)
        .and change { user.usage_records.metric("call_request").count }.by(1)
    end

    it "refuses a Free user at the call request limit with 422 and records nothing" do
      use(call_requests: 5, call_minutes: 14)

      expect { post call_requests_path, params: params }
        .to not_change(CallRequest, :count)
        .and not_change(UsageRecord, :count)
      expect(response).to have_http_status(:unprocessable_content)
      expect(body_text).to include("You have reached your monthly limit of 5 call requests")
    end

    it "refuses a Free user who has used all their call minutes" do
      use(call_requests: 3, call_minutes: 30)

      expect { post call_requests_path, params: params }.not_to change(CallRequest, :count)
      expect(body_text).to include("You have reached your monthly limit of 30 call minutes")
    end

    it "keeps neither the call request nor its usage when recording usage fails" do
      allow(UsageRecorder).to receive(:record_call_request).and_raise(ActiveRecord::RecordInvalid)

      post call_requests_path, params: params

      expect(response).not_to have_http_status(:redirect)
      expect(CallRequest.where(user: user)).to be_empty
    end

    it "does not record usage for an invalid call request" do
      expect { post call_requests_path, params: { call_request: { task_description: "" } } }
        .not_to change(UsageRecord, :count)
    end
  end
end

RSpec::Matchers.define_negated_matcher :not_change, :change
