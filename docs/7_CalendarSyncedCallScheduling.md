# Feature 7: Calendar-Synced Call Scheduling

**Owner:** Kamal Nawbar

Pro users can schedule calls around conflicts on their connected calendar.
Times are shown in the calendar's time zone.

## User Story 1: Find an available time

As a Pro user, I want to check my calendar before scheduling a call so
that I can avoid conflicts.

- A free 3:00 PM slot is available to select.
- A 3:00 PM slot overlapping another event is unavailable.
- If another event ends at exactly 3:00 PM, the 3:00 PM slot is available.

## User Story 2: Book a call

As a Pro user, I want to confirm an available slot so that the agent can
make the call at the scheduled time.

- Confirming an available 3:00 PM slot saves the scheduled time and links the request to the ID of the single calendar event created for 3:00–3:30 PM.
- If the slot becomes busy before confirmation, the app displays a conflict and leaves the request unscheduled.
- If the calendar provider cannot create the event, the app displays a retry message and leaves the request unscheduled.

## User Story 3: Keep my schedule in sync

As a Pro user, I want my call schedule to reflect calendar changes so
that the app shows the correct time.

- When the calendar provider moves the linked event, the request displays the new time.
- A Pro user without a calendar connection sees a Connect calendar link and cannot book a slot.
- A Free user sees an Upgrade to Pro link and cannot book a slot.
- A Pro user with a read-only calendar connection is prompted to grant booking permission. The Schedule call button is hidden and no event is created.
- A signed-in user opening another user's scheduling page receives a 404. The other user's request remains unscheduled and no event is created.

## MVC Components

- **Models:** Reuse `CallRequest#scheduled_time` and add a calendar event ID
  to link the request to the provider's event. Reuse the user's calendar
  integration to identify their connected account.
- **Views:** A scheduling form with available times, the calendar time zone,
  and messages for conflicts or missing access. The call request page shows
  the current scheduled time.
- **Controllers and service:** `CallSchedulesController` checks ownership,
  plan, and calendar permissions before booking. `CallCalendarScheduling`
  rechecks availability and creates the event. A verified provider callback
  passes event changes to the scheduling service to update the linked request.

Feature 11 connects Google Calendar with read-only access. If a Pro user
opens scheduling with that connection, the scheduling page prompts them
to grant booking permission. The OAuth flow for requesting and granting
that additional permission is outside the scope of this BDD spec.