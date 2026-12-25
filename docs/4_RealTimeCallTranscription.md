# Feature 4: Real-Time Call Transcription

**Owner:** Kamal Nawbar

## User Story 1: Follow a call live

As a Pro user, I want to read my call's transcript as the conversation happens so that I can follow the call without listening to it.

- When I open an in-progress call before anyone speaks, I see “Waiting for speech.”
- When the transcription service delivers a new line, I see it with its speaker label without refreshing the page.
- When the same transcript segment is delivered twice, I see it only once.

## User Story 2: Understand the conversation

As a Pro user, I want to see who said what and in what order so that I can follow the conversation clearly.

- When the agent and the business speak, their lines are labeled “Agent” and “Business” and appear in conversation order.
- When an earlier line arrives late, it appears before the later line in the transcript.
- When I open a completed call, I see that the call ended and can still read its saved transcript.

## User Story 3: Keep live transcripts private

As a Pro user, I want live transcript access limited to eligible users who own the call so that my conversations stay private.

- A Pro user can open the live transcript for their own in-progress call.
- A Free user opening their own call sees an upgrade prompt and no live transcript feed.
- A signed-in user opening another user's live transcript gets a 404 and sees no transcript content.

## MVC Components

- **Models:** Reuse `Call` and `CallRequest` for call state and ownership.
  Use the project spec's `Transcript` model, linked to the call by `call_id`.
  While a call is live, save each line in `Transcript#timestamped_segments`
  with its sequence number, timestamp, speaker label, and text. Keep one
  entry per sequence number and display the lines in sequence order.
  When the call ends, save the final transcript in `Transcript#full_text`.
  The completed-call page reads that field.
- **View:** A live transcript page with speaker labels, a waiting state, a call-ended message, and an upgrade prompt for Free users.
- **Controller and channel:** A live transcript controller checks call ownership and plan eligibility. An Action Cable channel repeats those checks before subscribing the browser to updates for that call.