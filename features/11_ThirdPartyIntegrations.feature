Feature: Third-Party Integrations
  As a Pro user
  I want to connect and disconnect Google Calendar and my email account through OAuth 2.0
  So that the AI agent can use dates and order numbers from them during my calls

  # Stored statuses are "connected" and "reconnect_needed". A provider card shows
  # "Not connected" when the user has no integration record for that provider.

  # ---------- User Story 1: Connect Google Calendar ----------

  Scenario: Pro user connects Google Calendar
    Given I am signed in as a Pro tier user
    And Google will approve calendar access for "harsh.calendar@gmail.com"
    And I am on the integrations page
    When I press "Connect Google Calendar"
    Then I should be on the integrations page
    And I should see "Google Calendar connected"
    And the "Google Calendar" integration should show the account "harsh.calendar@gmail.com"
    And the "Google Calendar" integration should have the status "Connected"

  Scenario: Connected calendar token is encrypted in the database
    Given I am signed in as a Pro tier user
    And Google will approve calendar access for "harsh.calendar@gmail.com"
    And I am on the integrations page
    When I press "Connect Google Calendar"
    Then I should have 1 "google_calendar" integration
    And the Google Calendar access token should be stored as ciphertext in the database

  Scenario: Users only see and own their own integrations
    Given I am signed in as a Pro tier user
    And another user has connected Google Calendar as "someone.else@gmail.com"
    And Google will approve calendar access for "harsh.calendar@gmail.com"
    And I am on the integrations page
    When I press "Connect Google Calendar"
    Then I should have 1 "google_calendar" integration
    And the other user should still have 1 "google_calendar" integration
    And the "Google Calendar" integration should show the account "harsh.calendar@gmail.com"
    And I should not see "someone.else@gmail.com"

  Scenario: User denies access on the Google consent screen
    Given I am signed in as a Pro tier user
    And Google will deny access
    And I am on the integrations page
    When I press "Connect Google Calendar"
    Then I should see "Google Calendar was not connected"
    And I should have 0 "google_calendar" integrations

  Scenario: Connecting a different Google account replaces the old calendar
    Given I am signed in as a Pro tier user
    And my Google Calendar is already connected as "old.account@gmail.com"
    And Google will approve calendar access for "new.account@gmail.com"
    And I am on the integrations page
    When I press "Connect Google Calendar"
    Then I should have 1 "google_calendar" integration
    And the "Google Calendar" integration should show the account "new.account@gmail.com"
    And I should not see "old.account@gmail.com"

  # ---------- User Story 2: Connect an email account ----------

  Scenario: Pro user connects an email account with read-only access
    Given I am signed in as a Pro tier user
    And Google will approve email access for "harsh.mail@gmail.com"
    And I am on the integrations page
    When I press "Connect Email"
    Then I should see "Email connected"
    And the "Email" integration should show the account "harsh.mail@gmail.com"
    And I should see "Read-only access"

  Scenario: Free tier user is asked to upgrade instead of connecting
    Given I am signed in as a Free tier user
    When I go to the integrations page
    Then I should see "Integrations are a Pro feature"
    And I should see an "Upgrade to Pro" link
    And I should not see a "Connect Google Calendar" button
    And I should not see a "Connect Email" button

  Scenario: User approves Google sign-in but unticks the email read permission
    Given I am signed in as a Pro tier user
    And Google will approve email access for "harsh.mail@gmail.com" without the read permission
    And I am on the integrations page
    When I press "Connect Email"
    Then I should see "Email access needs read permission"
    And I should have 0 "email" integrations

  # ---------- User Story 3: Manage and disconnect integrations ----------

  Scenario: Pro user disconnects Google Calendar
    Given I am signed in as a Pro tier user
    And my Google Calendar is already connected as "harsh.calendar@gmail.com"
    And I am on the integrations page
    When I press "Disconnect Google Calendar"
    Then I should see "Google Calendar disconnected"
    And I should have 0 "google_calendar" integrations
    And the "Google Calendar" integration should have the status "Not connected"

  Scenario: Pro user disconnects their email account
    Given I am signed in as a Pro tier user
    And my email account is already connected as "harsh.mail@gmail.com"
    And I am on the integrations page
    When I press "Disconnect Email"
    Then I should see "Email disconnected"
    And I should have 0 "email" integrations
    And the "Email" integration should have the status "Not connected"
    And I should not see "harsh.mail@gmail.com"

  @allow-rescue
  Scenario: User cannot disconnect another user's integration
    Given I am signed in as a Pro tier user
    And another user has connected Google Calendar as "someone.else@gmail.com"
    When I send a request to disconnect the other user's integration
    Then the other user's integration should still exist

  Scenario: Expired token with no refresh token shows that a reconnect is needed
    Given I am signed in as a Pro tier user
    And my Google Calendar is already connected as "harsh.calendar@gmail.com"
    But my Google Calendar access token has expired and there is no refresh token
    When I go to the integrations page
    Then the "Google Calendar" integration should have the status "Reconnect needed"
    And I should see a "Reconnect Google Calendar" button

  Scenario: Access revoked from the Google account is detected on refresh
    Given I am signed in as a Pro tier user
    And my Google Calendar is already connected as "harsh.calendar@gmail.com"
    But I revoked the app's access from my Google account
    When I go to the integrations page
    Then the "Google Calendar" integration should be saved as "reconnect_needed"
    And the "Google Calendar" integration should have the status "Reconnect needed"
    And I should see a "Reconnect Google Calendar" button
