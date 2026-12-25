# Feature 11: Third-Party Integrations

**Owner:** Harsh Agarwal
**Target user:** End User (Pro tier)
**Spec reference:** `docs/project_specification/feature_list.md`, row 11

Pro users connect and disconnect Google Calendar and an email account through OAuth 2.0, so the AI agent can pull context such as dates and order numbers into a call.

## User Story 1: Connect Google Calendar

As a Pro user
I want to connect my Google Calendar through Google sign-in
So that the agent can see my availability when it books appointments for me

**Acceptance criteria**
- **Happy path:** Given I am a Pro user with no calendar connected, when I press "Connect Google Calendar" and approve access on Google's consent screen, then I return to the integrations page, see "Google Calendar connected", and see the Google account email that was linked.
- **Happy path:** After connecting, the integration is stored with its access token encrypted in the database and shows a status of "Connected".
- **Happy path (isolation):** Given another user has connected their own Google Calendar, when I open my integrations page, then I see only my own account email and my integration count is unaffected by theirs.
- **Sad path:** Given I press "Connect Google Calendar", when I deny access on Google's consent screen, then I see "Google Calendar was not connected" and no integration is saved.
- **Edge path:** Given Google Calendar is already connected with one Google account, when I connect again with a different Google account, then the existing connection is replaced (one calendar per user) and the page shows the new account email only.

## User Story 2: Connect an email account

As a Pro user
I want to connect my email account with read-only access
So that the agent can find order numbers and confirmations without me copying them in

**Acceptance criteria**
- **Happy path:** Given I am a Pro user, when I press "Connect Email" and approve read-only access, then I see "Email connected" and the page states that access is read-only.
- **Sad path:** Given I am a Free tier user, when I open the integrations page, then I see that integrations are a Pro feature with an "Upgrade to Pro" link, and no "Connect" buttons are shown.
- **Edge path:** Given I approve the Google consent screen but untick the email read permission, when I return to the app, then I see "Email access needs read permission" and the email integration is not saved.

## User Story 3: Manage and disconnect integrations

As a Pro user
I want to see and remove the accounts I have connected
So that I stay in control of what the agent can access

**Acceptance criteria**
- **Happy path:** Given Google Calendar is connected, when I press "Disconnect Google Calendar", then I see "Google Calendar disconnected", the integration record and its tokens are deleted, and the card shows "Not connected".
- **Happy path:** Given my email account is connected, when I press "Disconnect Email", then I see "Email disconnected", the email integration is deleted, and the email card shows "Not connected".
- **Sad path:** Given another user has a connected integration, when I send a request to disconnect it, then the request is rejected and their integration is unchanged.
- **Edge path (expired):** Given my access token has expired and there is no refresh token to renew it, when I open the integrations page, then the card shows "Reconnect needed" with a "Reconnect Google Calendar" button.
- **Edge path (revoked):** Given I revoked the app's access from my Google account, when the app tries to refresh the token and Google answers `invalid_grant`, then the integration's status is saved as `reconnect_needed` and the card shows "Reconnect needed".

**Status values.** Only two statuses are stored: `connected` and `reconnect_needed`. "Not connected" is not a stored status; it is what a provider card shows when the user has no integration record for that provider (never connected, or disconnected, since disconnecting deletes the record).

**Out of scope:** Outlook / Microsoft 365 accounts, writing events to the calendar, and sending email from a connected account.

## MVC Components

- **Model:** `Integration` with `user_id:references`, `provider:string` (`google_calendar` or `email`), `account_email:string`, `scopes:string`, `access_token:text`, `refresh_token:text`, `expires_at:datetime`, `status:string` (`connected` default, `reconnect_needed`). `encrypts :access_token, :refresh_token` (Active Record encryption). `belongs_to :user`, validates provider and status inclusion and a unique `[user_id, provider]` pair. `User has_many :integrations, dependent: :destroy`.
- **OAuth 2.0 setup:** `omniauth-google-oauth2` and `omniauth-rails_csrf_protection`. Two OmniAuth strategies are registered from the same gem using its `name:` option, one per integration, because each asks Google for a different scope:

  | OmniAuth strategy | Scope requested | Saved as `provider` | Start route | Callback route |
  |---|---|---|---|---|
  | `:google_calendar` | `calendar.readonly` | `google_calendar` | `POST /auth/google_calendar` | `GET /auth/google_calendar/callback` |
  | `:google_email` | `gmail.readonly` | `email` | `POST /auth/google_email` | `GET /auth/google_email/callback` |

  Denied consent goes to `GET /auth/failure`.
- **Token client:** `GoogleTokenClient#refresh(integration)` exchanges the refresh token for a new access token and raises `GoogleTokenClient::RevokedError` when Google returns `invalid_grant`. The app looks it up through `Rails.application.config.x.google_token_client`, so tests can swap in a fake client without network calls or mocking libraries.
- **Views:** `integrations/index.html.erb`, one card per provider (`data-integration="Google Calendar"` / `"Email"`) showing status ("Connected", "Reconnect needed" or "Not connected"), linked account email and scope, with Connect, Disconnect or Reconnect buttons; an upgrade notice partial for Free tier users.
- **Controllers:**
  - `IntegrationsController#index`: lists `current_user.integrations`. Before rendering, it refreshes any expired token through the token client and marks the integration `reconnect_needed` on `RevokedError` or when there is no refresh token.
  - `IntegrationsController#destroy`: finds the record through `current_user.integrations.find`, so another user's id returns 404, and then deletes it.
  - `OmniauthCallbacksController#create`: handles both callback routes. It maps the strategy name to `provider`, rejects the email integration when `gmail.readonly` is missing from the granted scopes, and creates or replaces the user's single integration for that provider.
  - `OmniauthCallbacksController#failure`: handles denied consent.
  - A `require_pro_tier` before-action guards the connect and callback routes.
