# Feature 10: Usage Dashboard

**Target user:** End User (Free and Pro tiers)
**Spec reference:** `docs/project_specification/feature_list.md` (Usage Dashboard), `core_requirements.md` sections 2.7 (Subscription Tiers & Feature Toggling) and 2.8 (Usage Tracking & Auditing)

The usage dashboard shows how many call requests and call minutes a user has used in the current billing period, compared with their tier's monthly limits. It reads the append-only `UsageRecords` table from spec 2.8, so the numbers on the dashboard are the same numbers that `Subscriptions::UsageLimiter` uses to block new call requests once a limit is reached.

| Tier | Call requests / month | Call minutes / month | Billing period |
|---|---|---|---|
| Free | 5 | 30 | Calendar month (1st to last day of the month) |
| Pro | 100 | 600 | Follows the Stripe subscription (e.g. Nov 15 to Dec 14 when it renews on Dec 15) |

Limits come from `config/plans.yml`. Call minutes are counted per call and rounded up to the next whole minute, the same way telephony providers bill. A call that never connected still counts as a call request but adds no minutes.

## User Story 1: See my usage against my plan's limits

As a signed-in user
I want to see how many call requests and call minutes I have used this billing period, and how many I have left
So that I know whether I can keep delegating calls this month

**Acceptance criteria**
- **Happy path:** Given I am a Free user who has used 2 call requests and 12 call minutes this billing period, when I open the usage dashboard, then I see "2 of 5 call requests used", "12 of 30 call minutes used", "3 call requests remaining" and "18 call minutes remaining".
- **Happy path:** Given I am a Pro user, when I open the usage dashboard, then my usage is measured against the Pro limits ("of 100 call requests", "of 600 call minutes").
- **Happy path:** Given I have not placed any calls this billing period, when I open the dashboard, then I see "0 of 5 call requests used" and "You have not placed any calls this billing period" instead of an empty table.
- **Sad path:** Given I am not signed in, when I try to open the usage dashboard, then I am sent to the sign-in page.
- **Edge path:** Given another user has used call requests this period, when I open my dashboard, then only my own usage is counted.

## User Story 2: Understand my billing period and what used my allowance

As a signed-in user
I want to see when my billing period started, when it resets, and which calls used my minutes
So that I can plan my calls and check that my usage is correct

**Acceptance criteria**
- **Happy path:** Given I am a Free user and today is November 26, 2026, when I open the dashboard, then I see "Billing period: November 1, 2026 to November 30, 2026" and "Usage resets on December 1, 2026".
- **Happy path:** Given I am a Pro user whose billing period started on November 15, 2026, when I open the dashboard, then I see "Billing period: November 15, 2026 to December 14, 2026" and "Usage resets on December 15, 2026".
- **Edge path:** Given I am a Pro user whose billing period started on January 31, 2027 and renews on February 28, 2027, and I used calls on January 29 (the previous period), when I open the dashboard on February 20, 2027, then I see "Billing period: January 31, 2027 to February 27, 2027" and "Usage resets on February 28, 2027", and the January 29 usage is not counted.
- **Happy path:** Given I placed calls this billing period, when I open the dashboard, then a breakdown lists each call's business, date and minutes used, and the totals match the breakdown.
- **Edge path:** Given I used call requests in the previous billing period, when I open the dashboard, then they are not counted; and on the first day of a new period (December 1) my usage starts again at 0.
- **Edge path:** Given a call lasted 61 seconds and another call was not answered (0 seconds), when the calls are recorded, then the first counts as 2 minutes, the second as 0 minutes, and both count as call requests.

## User Story 3: Be warned before and when I hit my limit

As a signed-in user
I want to be warned when I am close to my monthly limit and told clearly when I have reached it
So that I am not surprised when the agent will not take a new call

**Acceptance criteria**
- **Happy path:** Given I have used 80% or more of a limit (e.g. 4 of 5 call requests), when I open the dashboard, then I see "You have used 80% of your monthly call requests" and the meter shows 80%.
- **Happy path:** Given I am a Free user who has used all 5 call requests, when I open the dashboard, then I see "You have reached your monthly call request limit" and an "Upgrade to Pro" link.
- **Sad path:** Given I am a Free user who has used all 5 call requests, when I submit a new call request, then I see "You have reached your monthly limit of 5 call requests", no call request is created, and no usage is recorded (the API returns `429 Too Many Requests`, spec 2.7).
- **Sad path:** Given I am a Free user who has used 3 of 5 call requests but all 30 call minutes, when I submit a new call request, then I see "You have reached your monthly limit of 30 call minutes", no call request is created, and no usage is recorded. Reaching either limit blocks new calls.
- **Edge path:** Given a call ran past my minute limit (32 of 30 minutes), when I open the dashboard, then I see "32 of 30 call minutes used" and "0 call minutes remaining" (never a negative number), and the meter is capped at 100%.
- **Edge path:** Given I am a Pro user at my limit, when I open the dashboard, then I see the limit message but no "Upgrade to Pro" link, because Pro is already the highest tier.

**Out of scope:** Charging for overage (usage past the limit is blocked, not billed), usage history for earlier billing periods, usage charts over time, and admin changes to tier limits (feature 15, Tier & Feature Flag Configuration).

## MVC Components

- **Models:**
  - `UsageRecord` (new table from spec 2.8): `user_id:references`, `call_id:references` (optional, set for `call_minutes`), `metric:string` (`call_request`, `call_minutes`), `quantity:integer`, `billing_period_start:date`, `created_at`. `belongs_to :user`, `belongs_to :call, optional: true`; validates `metric` inclusion and `quantity >= 0`; read-only after creation (append-only). Scopes `for_period(start)` and `metric(name)`. Index on `[user_id, billing_period_start, metric]`.
  - `BillingPeriod` (plain Ruby value object): built from a user and the current date. Free users get the calendar month. Pro users get both boundaries from their `Subscription`: `starts_on` is `current_period_start` and `resets_on` is `renewal_date` (Stripe's `current_period_start` and `current_period_end`), with `ends_on` the day before `resets_on`. Nothing is derived by subtracting a month, so month-end periods (e.g. January 31 to February 27) come out right. Exposes `starts_on`, `ends_on` and `resets_on`.
  - `Subscription` (feature 9) gains a `current_period_start:date` column, which feature 9's webhook handler keeps in sync with Stripe alongside `renewal_date`.
  - `UsageSummary` (plain Ruby object used by the view and the API): calls used, minutes used, limits from `Plan` (`config/plans.yml`), remaining (never below 0), percentage used (capped at 100), and `near_limit?` (80% or more) / `at_limit?` per metric.
  - Existing `User`, `CallRequest`, `Call` and `BusinessContact` provide the per-call breakdown (`User has_many :usage_records`).
- **Services:**
  - `UsageRecorder.record_call_request(call_request)` writes a `call_request` record when a call request is created.
  - `UsageRecorder.record_call_minutes(call)` writes a `call_minutes` record with `call.duration` rounded up to whole minutes; the telephony webhook job calls it when a call ends.
  - `Subscriptions::UsageLimiter` checks the `UsageSummary` before a `CallRequest` is created and blocks it when either limit (call requests or call minutes) has been reached.
- **Views:**
  - `usage/show.html.erb`: the billing period and reset date, one meter per metric (`data-usage-meter="call_requests"` / `"call_minutes"`, with `role="progressbar"` and `aria-valuenow` set to the capped percentage), "X of Y used" and "N remaining" text, warning and limit banners (with an "Upgrade to Pro" link for Free users), and the breakdown table (`data-usage-breakdown`) of this period's calls, or an empty-state message.
  - `call_requests/new.html.erb` (feature 0) shows the limit-reached error.
- **Controllers:**
  - `UsageController#show` (`GET /usage`): requires sign-in, builds the `BillingPeriod` and `UsageSummary` for `current_user` only.
  - `Api::V1::UsageController#show` (`GET /api/v1/usage`): the same summary as JSON for the React client; Pundit scopes it to the current user.
  - `CallRequestsController#create` (feature 0): calls `Subscriptions::UsageLimiter` first; at the limit it re-renders the form with the limit message (HTML) or returns `429` (API), and creates neither the call request nor a usage record.

## Implementation notes

- Route: `GET /usage` (`UsageController#show`). The page reads `UsageSummary`, which sums `UsageRecord` rows for the user's current `BillingPeriod`.
- `CallRequestsController#create` (feature 0) checks `Subscriptions::UsageLimiter` first, then saves the call request and its `call_request` usage record in one transaction, so neither is kept without the other.
- `Subscriptions::WebhookHandler` (feature 9) stores Stripe's `current_period_start` on the subscription next to `renewal_date`. Both are read from the subscription item (`items.data[0]`), where Stripe API version `2026-02-25.clover` puts them.
- `UsageRecord` rows are read-only once saved; deleting a user removes them with `delete_all`.
- Not built in this increment: `Api::V1::UsageController` and the `429` response for the API, and calling `UsageRecorder.record_call_minutes` from the telephony webhook job, which does not exist yet.
