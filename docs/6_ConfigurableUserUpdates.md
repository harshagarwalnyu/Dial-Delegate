# Feature 6: Configurable User Updates

**Owner:** Kamal Nawbar

Free and Pro users can choose which call updates they receive in the app
and whether they receive a weekly recap.

## User Story 1: Save update preferences

As a user, I want to choose which call updates I receive so that I can
keep my inbox relevant.

- **Happy path:** Given completed-call alerts are off, when I enable them and save, then they are still on when I reopen preferences.
- **Happy path:** Given failed-call alerts are on, when I disable them and save, then they are still off when I reopen preferences.
- **Sad path:** Given my recap frequency is Weekly, when I submit an unsupported frequency, then the app rejects the update and my frequency stays Weekly.
- **Edge path:** Given completed-call alerts are on, when I turn them off and leave without saving, then they are still on when I reopen preferences.

## User Story 2: Receive the updates I enabled

As a user, I want to receive updates for the call outcomes I care about
so that I can learn what happened without opening each call.

- **Happy path:** Given completed-call alerts are on, when my completed call is processed, then its alert appears in my inbox.
- **Sad path:** Given failed-call alerts are off and completed-call alerts are on, when both outcomes are processed, then my inbox shows the completed-call alert and excludes the failed-call alert.
- **Sad path:** Given another user and I both have completed-call alerts enabled, when both calls are processed, then my inbox shows my alert and excludes theirs.
- **Edge path:** Given my completed-call alert is enabled, when the same completion event is processed twice, then my inbox shows one alert for that call.

## User Story 3: Choose recap frequency

As a user, I want to control how often I receive recaps so that I can
review my call outcomes on my schedule.

- **Happy path:** Given my recaps are off, when I select Weekly and save, then Weekly is still selected when I reopen preferences.
- **Sad path:** Given weekly recaps are off and completed-call alerts are on, when both jobs process an eligible completed call, then the individual call alert appears without a weekly recap.
- **Edge path:** Given weekly recaps are on and I have calls on both sides of the weekly cutoff, when the previous week's recap is processed, then it includes the previous week's call and excludes the current week's call.

## MVC Components

- **Models:** Add `UpdatePreference` for each user's alert settings and recap frequency.
  Add `UserUpdate` for inbox entries. Reuse `Call` and `CallRequest` for outcomes
  and ownership.
- **Views:** An update preferences form and a My Updates inbox for alerts and recaps.
- **Controllers and jobs:** `UpdatePreferencesController` loads and saves the
  signed-in user's preferences. `UserUpdatesController#index` shows only that user's
  updates. Background jobs create outcome alerts and weekly recaps based on those
  preferences and prevent duplicate entries.