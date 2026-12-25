# Feature 13: Call Quality Review

**Owner:** Harsh Agarwal
**Target user:** Employee / Platform Administrator (staff-only)
**Spec reference:** `docs/project_specification/feature_list.md`, row 13

Staff review failed or disputed calls and their transcripts, flag mistakes the AI agent made, and resolve the issues users raise about a call.

## User Story 1: Review failed and disputed calls

As an employee
I want a review queue of failed and disputed calls with their transcripts
So that I can find the calls that went wrong without searching through every call

**Acceptance criteria**
- **Happy path:** Given there are failed, disputed and completed calls, when I open the call review queue, then I see the failed and disputed calls with their business name and outcome, and I do not see calls that completed without a dispute.
- **Happy path:** Given a call is in the queue, when I open it, then I see its full transcript, outcome status and the business that was called.
- **Sad path:** Given I am signed in as a regular user, when I try to open the call review queue, then I see "You are not authorized to view that page" and I am sent to the home page.
- **Edge path:** Given no calls have failed or been disputed, when I open the call review queue, then I see "No calls need review" and the queue has no rows.

## User Story 2: Flag agent mistakes

As an employee
I want to flag a mistake the agent made on a call, with a category and a note
So that the team can track recurring agent errors and improve the agent

**Acceptance criteria**
- **Happy path:** Given I am reviewing a call, when I choose a mistake category, add a note and press "Flag Mistake", then I see "Mistake flagged" and the flag appears in the call's flag list with my name and the note.
- **Sad path:** Given I am reviewing a call, when I press "Flag Mistake" without choosing a category, then I see "Category can't be blank" and no flag is saved.
- **Edge path:** Given a call failed before anyone answered and has no transcript, when I open it, then I see "No transcript available" and I can still flag a mistake for it.

## User Story 3: Resolve user disputes

As an employee
I want to resolve a user's dispute about a call with a written resolution
So that the user's issue is closed and there is a record of what we did

**Acceptance criteria**
- **Happy path:** Given a call has an open dispute, when I enter a resolution note and press "Resolve Dispute", then I see "Dispute resolved", the dispute shows as resolved by me, and the call leaves the review queue.
- **Sad path:** Given a call has an open dispute, when I press "Resolve Dispute" with an empty resolution note, then I see "Resolution note can't be blank" and the dispute stays open.
- **Edge path:** Given another employee resolves the dispute while I have it open, when I press "Resolve Dispute", then I see "This dispute was already resolved", the other employee's resolution is kept, and my stale form is not saved.

**Out of scope:** Automatically re-placing a call after a dispute (covered by Automated Follow-Ups, feature 5), refunds or billing changes, and notifying the user by email.

## MVC Components

- **Models:**
  - `Call` (existing): add `has_one :call_dispute` and `has_many :call_flags`, plus a `needs_review` scope returning calls with `outcome_status: "failed"` or an open dispute.
  - `CallDispute` with `call_id:references`, `user_id:references` (who raised it), `reason:text`, `status:string` (`open`, `resolved`), `resolution_note:text`, `resolved_by_id:references` (to `users`), `resolved_at:datetime`, `lock_version:integer` (default 0, not null). Validates `resolution_note` presence when resolving and uses optimistic locking (`lock_version`) so two staff can't resolve it twice.
  - `CallFlag` with `call_id:references`, `flagged_by_id:references` (to `users`), `category:string` (`Wrong information given`, `Misunderstood the task`, `Called the wrong business`, `Rude or unclear speech`), `note:text`. Validates `category` presence and inclusion.
- **Views:** `call_reviews/index.html.erb` (queue table with business, outcome, dispute status and a "Review" link), `call_reviews/show.html.erb` (transcript, call details, flag form and flag list, dispute panel with resolution form, which carries `lock_version` as a hidden field).
- **Controllers:** `CallReviewsController` with `index` and `show`, `CallFlagsController#create` (nested under the call), and `CallDisputesController#update` for resolving, which rescues `ActiveRecord::StaleObjectError` and shows "This dispute was already resolved". All three use a `require_staff` before-action that lets only `employee` and `admin` roles through and redirects everyone else home.
