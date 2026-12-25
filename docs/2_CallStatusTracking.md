# Call Status Tracking User Stories + Acceptance Criteria

Feature Description:

Displays the current and final status of an AI-initiated call, allowing users to determine whether their requested task is pending, in progress, completed, or failed.

## User Story 1

As an end user, I want to view the current status of a specific call request so that I can tell whether my task is still pending, in progress, completed, cancelled, or failed.

**Acceptance Criteria**

1. (*Happy*) Given that I have a call request with status in progress, when I open that call request's page, then I see its task description and the status "In progress".
2. (*Sad*) Given that I am an authenticated user who hasn't made any call requests, when I open a call request page that does not exist, then I see a not found error.
3. (*Sad*) Given that another user has a call request, when I open that call request's page, then I see a not found error.
4. (*Edge*) Given that my call request was cancelled while it was in progress, when I open that call request's page, then I see the status "Cancelled".

## User Story 2

As an end user, I want to be able to have a high level overview of all my pending, in progress, completed, cancelled, and failed requests so that I can review my active or inactive tasks.

**Acceptance Criteria**

1. (*Happy*) Given that I have made call requests, when I open my call requests page, then I see each of my call requests listed.
2. (*Sad*) Given that another user has call requests, when I try to open the call requests page for that other user, then I see a not found error.
3. (*Edge*) Given that I have not made any call requests, when I open my call requests page, then I see "You have no call requests".
4. (*Edge*) Given that I have made 30 call requests, when I open my call requests page, then I see 25 call requests and a "Next page" link.

## User Story 3

As an end user, I want to have a timeline for each call request so that I can view how tasks are progressing, identify failure points, and understand final outcomes.

**Acceptance Criteria**

1. (*Happy*) Given that my call request has a call attempt, when I open that call request's page, then I see the attempt's start time, end time, and outcome status (e.g. "Connected").
2. (*Sad*) Given that another user's call request has call attempts, when I open that call request's page, then I see a not found error and none of its call attempts.
3. (*Edge*) Given that my call request is still pending with no call attempts yet, when I open that call request's page, then I see the status "Pending" and "No call attempts yet".
4. (*Edge*) Given that my call request had a failed attempt followed by a retry, when I open that call request's page, then I see the failed attempt ("No answer") before the later attempt ("Connected"), and the final status "Completed".

## Model-View-Controller Components

**Model(s)**

- A `CallRequest` model with `user_id:integer` and `status:string` attributes, where `status` is one of `pending`, `in_progress`, `completed`, `cancelled`, or `failed`. It belongs to a `User` and has many `Call`s.
- A `Call` model with `call_request_id:integer`, `start_time:datetime`, `end_time:datetime`, and `outcome_status:string` attributes. It belongs to a `CallRequest`.
- A `User` model that has many `CallRequest`s.

**View(s)**

- A `call_requests/index.html.erb` view listing the user's call requests and their statuses, with pagination.
- A `call_requests/show.html.erb` view showing a single call request's current status.
- A `call_requests/_timeline.html.erb` partial on the show page listing each call attempt in chronological order with its start time, end time, and outcome status.

**Controller(s)**

- A `CallRequestsController` with `index` and `show` actions, scoped to the signed-in user's call requests. Requests for a call request the user doesn't own return `404 Not Found`.
