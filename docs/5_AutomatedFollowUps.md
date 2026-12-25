# Automated Follow Ups User Stories + Acceptance Criteria

Feature Description:

Allows the AI agent to automatically follow up on unresolved calls or tasks so that multi-stage requests can continue toward completion without requiring the user to manually initiate each additional call.

## User Story 1

As an end user, I want the AI agent to automatically schedule a follow-up when a task attempt fails so that my request keeps moving toward completion without my interv.

**Acceptance Criteria**

1. (*Happy*) Given that I am an authenticated Pro user with a call request, when a call attempt ends with an `outcome_status` of `no_answer` or `voicemail`, I expect a follow-up to be scheduled with its `scheduled_at` set to the verified follow-up date and the request's `status` to stay `in_progress`.
2. (*Sad*) Given that I am an authenticated Pro user with a call request, when a call attempt ends with the request `completed`, I expect no follow-up to be scheduled.
3. (*Sad*) Given that I am an authenticated Free tier user with a call request, when a call attempt fails, I expect no follow-up to be scheduled.
4. (*Edge*) Given that a follow-up call is in progress for my call request, when the system tries to schedule another follow-up from the original failed attempt, I expect no new follow-up to be scheduled and the in-progress follow-up to continue.

## User Story 2

As an end user, I want scheduled follow-ups to be placed automatically when their scheduled time arrives so that my task continues without me having to start the call.

**Acceptance Criteria**

1. (*Happy*) Given that my call request has a follow-up with a `status` of `scheduled`, when the scheduler reaches its `scheduled_at` time, I expect a new call attempt to be placed for that request and the follow-up's `status` to be `placed`.
2. (*Sad*) Given that my call request has a follow-up whose `scheduled_at` is in the future, when the scheduler runs, I expect no call attempt to be placed.
3. (*Edge*) Given that a follow-up call attempt also fails and attempts remain, when that attempt ends, I expect another follow-up to be scheduled.
4. (*Edge*) Given that a follow-up's `scheduled_at` time passed while the scheduler was not running, when the scheduler next runs, I expect that follow-up to be placed exactly once.

## User Story 3

As an end user, I want follow-ups to stop automatically once my request is completed, cancelled, or out of attempts so that the agent doesn't keep calling a business unnecessarily.

**Acceptance Criteria**

1. (*Happy*) Given that a follow-up call attempt completes my task, when that attempt ends, I expect the request's `status` to be `completed` and no further follow-ups to be scheduled.
2. (*Sad*) Given that I cancelled my call request while a follow-up was scheduled, when the scheduler reaches its `scheduled_at` time, I expect no call attempt to be placed and the request's `status` to stay `cancelled`.
3. (*Edge*) Given that my call request has reached its maximum number of attempts, when the last attempt fails, I expect no further follow-up to be scheduled and the request's `status` to be `failed`.
4. (*Edge*) Given that I cancel my call request while a follow-up call is in progress, when that call ends, I expect no new follow-up to be scheduled and the request's `status` to stay `cancelled`.

## Model-View-Controller Components

**Model(s)**

- A `FollowUp` model with `call_request_id:integer`, `call_id:integer` (the failed attempt that triggered it), `scheduled_at:datetime`, and `status:string` attributes, where `status` is one of `scheduled`, `placed`, or `cancelled`. It belongs to a `CallRequest` and a `Call`, and `call_id` is unique so each failed attempt creates at most one follow-up.
- A `CallRequest` model that has many `FollowUp`s and a `MAX_ATTEMPTS` limit.
- A `Call` model that has one `FollowUp`.
- A `User` model with a `plan:string` attribute, where `plan` is either `free` or `pro`.

**View(s)**

- No new views. Placed follow-ups appear as call attempts in the existing `call_requests/_timeline.html.erb` partial from Call Status Tracking.

**Controller(s)**

- No new controllers. Follow-ups are scheduled and placed automatically, and the existing `CallRequestsController#show` action from Call Status Tracking displays them in the timeline.
