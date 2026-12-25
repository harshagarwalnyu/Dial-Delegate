# Call History & Transcript Review User Stories + Acceptance Criteria

Feature Description:

Provides access to previous AI calls and their transcripts so users can review past conversations, outcomes, and completed tasks.

## User Story 1

As an end user, I want each finished call request to show a short summary of its outcome so that I can see what was accomplished without reading the full transcript.

**Acceptance Criteria**

1. (*Happy*) Given that I am an authenticated user with a `completed`, `failed`, or `cancelled` call request, when I open that call request's page, I expect to see its `outcome_summary`.
2. (*Sad*) Given that I am an authenticated user, when I open the page for a call request I do NOT own, I expect the system to return `404 Not Found`.
3. (*Edge*) Given that I have a call request that is still `pending` or `in_progress`, when I open that call request's page, I expect to see no outcome summary.

## User Story 2

As an end user, I want to open the full transcript of any call attempt from my call request's timeline so that I can review exactly what the AI agent and the business said and confirm my task was handled correctly.

**Acceptance Criteria**

1. (*Happy*) Given that I am an authenticated user with a call request that has a completed call attempt, when I click "View transcript" on that attempt in the timeline, I expect to see each line of the transcript in the order it was spoken, with its speaker (Agent or Business) and what was said.
2. (*Sad*) Given that I am an authenticated user, when I open the transcript for a call attempt I do NOT own, I expect the system to return `404 Not Found`.
3. (*Edge*) Given that my call attempt ended with an `outcome_status` of `no_answer` and has no transcript, when I open that attempt's transcript, I expect to see a "No transcript available" message.
4. (*Edge*) Given that my call request had a failed attempt followed by a retry, when I open the transcript for each attempt, I expect to see only the transcript belonging to that attempt.

## User Story 3

As an end user, I want to search my call requests and their transcripts by keyword (e.g. business name or confirmation number) so that I can find specific details from a past conversation without reading through every call.

**Acceptance Criteria**

1. (*Happy*) Given that I am an authenticated user with a call request whose transcript contains "CONF-12345", when I search my call requests for "CONF-12345", I expect to see that call request in the results.
2. (*Sad*) Given that I am an authenticated user, when I search for a keyword that appears in none of my call requests or transcripts, I expect to see an empty list with a "No call requests match" message.
3. (*Sad*) Given that another user's transcript contains "CONF-12345", when I search for "CONF-12345", I expect that user's call request NOT to appear in my results.
4. (*Edge*) Given that I am an authenticated user with call requests, when I submit a blank search, I expect to see all of my call requests.

## Model-View-Controller Components

**Model(s)**

- The existing `CallRequest` model gains an `outcome_summary:text` attribute, set once the request is `completed`, `failed`, or `cancelled`, and a `search(keyword)` scope that matches the keyword against the request's `task_description` or the `transcript` of any of its calls.
- The existing `Call` model's `transcript:text` column (shared with Call Quality Review) stores each attempt's transcript, one line per utterance in the order spoken, prefixed with the speaker (e.g. `Agent: ...`, `Business: ...`). No new transcript model is added.

**View(s)**

- The existing `call_requests/show.html.erb` view shows the request's `outcome_summary` once it is finished, and no summary while it is `pending` or `in_progress`.
- The existing `call_requests/_timeline.html.erb` partial gets a "View transcript" link on each call attempt.
- A `calls/show.html.erb` view showing the attempt's `transcript` line by line, or a "No transcript available" message when it is blank.
- The existing `call_requests/index.html.erb` view gets a search box and a "No call requests match" message when a search returns no results.

**Controller(s)**

- A `CallsController` with a `show` action, nested under call requests and scoped to the signed-in user's call requests. Requests for a call the user doesn't own return `404 Not Found`.
- The existing `CallRequestsController`'s `index` action accepts a search keyword and filters the user's call requests with `CallRequest.search`. A blank search returns all of the user's call requests.
