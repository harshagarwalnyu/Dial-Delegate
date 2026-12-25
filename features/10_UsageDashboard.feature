Feature: Usage Dashboard
  As a signed-in user
  I want to see the call requests and call minutes I have used this billing period against my plan's limits
  So that I know how much I have left and am not surprised when I reach a limit

  # Limits (config/plans.yml): Free 5 call requests / 30 call minutes,
  # Pro 100 call requests / 600 call minutes per billing period.
  # Free billing periods are calendar months; Pro periods follow the Stripe subscription.

  Background:
    Given today is "November 26, 2026"

  # ---------- User Story 1: See my usage against my plan's limits ----------

  Scenario: Free user sees calls and minutes used against the Free limits
    Given I am signed in as a Free tier user
    And I have used 2 call requests and 12 call minutes this billing period
    When I go to the usage dashboard page
    Then I should see "2 of 5 call requests used"
    And I should see "12 of 30 call minutes used"
    And I should see "3 call requests remaining"
    And I should see "18 call minutes remaining"

  Scenario: Pro user's usage is measured against the Pro limits and billing period
    Given I am signed in as a Pro tier user
    And my Pro billing period started on "November 15, 2026"
    And I have used 40 call requests and 250 call minutes this billing period
    When I go to the usage dashboard page
    Then I should see "40 of 100 call requests used"
    And I should see "250 of 600 call minutes used"
    And I should see "Billing period: November 15, 2026 to December 14, 2026"
    And I should see "Usage resets on December 15, 2026"

  Scenario: New user with no usage sees an empty dashboard
    Given I am signed in as a Free tier user
    When I go to the usage dashboard page
    Then I should see "0 of 5 call requests used"
    And I should see "0 of 30 call minutes used"
    And I should see "You have not placed any calls this billing period"

  Scenario: Visitor who is not signed in is sent to sign in
    Given I am not signed in
    When I go to the usage dashboard page
    Then I should be on the sign in page

  Scenario: Another user's usage is not counted on my dashboard
    Given I am signed in as a Free tier user
    And I have used 1 call request and 3 call minutes this billing period
    And another user has used 4 call requests and 20 call minutes this billing period
    When I go to the usage dashboard page
    Then I should see "1 of 5 call requests used"
    And I should see "3 of 30 call minutes used"

  # ---------- User Story 2: Understand my billing period and what used my allowance ----------

  Scenario: Free user sees the calendar-month billing period and reset date
    Given I am signed in as a Free tier user
    When I go to the usage dashboard page
    Then I should see "Billing period: November 1, 2026 to November 30, 2026"
    And I should see "Usage resets on December 1, 2026"

  Scenario: Pro billing period that starts on the last day of a month uses the subscription's dates
    Given today is "February 20, 2027"
    And I am signed in as a Pro tier user
    And my Pro billing period started on "January 31, 2027" and renews on "February 28, 2027"
    And I used 2 call requests and 10 call minutes on "January 29, 2027", in the previous billing period
    And I have used 1 call request and 4 call minutes this billing period
    When I go to the usage dashboard page
    Then I should see "Billing period: January 31, 2027 to February 27, 2027"
    And I should see "Usage resets on February 28, 2027"
    And I should see "1 of 100 call requests used"
    And I should see "4 of 600 call minutes used"

  Scenario: Breakdown lists the calls that used this period's allowance
    Given I am signed in as a Free tier user
    And I placed these calls this billing period:
      | business       | date              | duration_seconds | outcome   |
      | Con Edison     | November 3, 2026  | 245              | completed |
      | Delta Airlines | November 10, 2026 | 600              | completed |
    When I go to the usage dashboard page
    Then the usage breakdown should list "Con Edison" on "November 3, 2026" with 5 minutes
    And the usage breakdown should list "Delta Airlines" on "November 10, 2026" with 10 minutes
    And I should see "2 of 5 call requests used"
    And I should see "15 of 30 call minutes used"

  Scenario: Usage from the previous billing period is not counted
    Given I am signed in as a Free tier user
    And I used 4 call requests and 25 call minutes in the previous billing period
    And I have used 1 call request and 5 call minutes this billing period
    When I go to the usage dashboard page
    Then I should see "1 of 5 call requests used"
    And I should see "5 of 30 call minutes used"

  Scenario: Usage starts again at zero on the first day of a new billing period
    Given I am signed in as a Free tier user
    And I have used 5 call requests and 30 call minutes this billing period
    When the date changes to "December 1, 2026"
    And I go to the usage dashboard page
    Then I should see "0 of 5 call requests used"
    And I should see "0 of 30 call minutes used"
    And I should see "Billing period: December 1, 2026 to December 31, 2026"

  Scenario: Call minutes are rounded up and unanswered calls add no minutes
    Given I am signed in as a Free tier user
    And I placed these calls this billing period:
      | business       | date              | duration_seconds | outcome   |
      | Con Edison     | November 3, 2026  | 61               | completed |
      | Delta Airlines | November 10, 2026 | 0                | no_answer |
    When I go to the usage dashboard page
    Then the usage breakdown should list "Con Edison" on "November 3, 2026" with 2 minutes
    And the usage breakdown should list "Delta Airlines" on "November 10, 2026" with 0 minutes
    And I should see "2 of 5 call requests used"
    And I should see "2 of 30 call minutes used"

  # ---------- User Story 3: Be warned before and when I hit my limit ----------

  Scenario: User close to the limit sees a warning
    Given I am signed in as a Free tier user
    And I have used 4 call requests and 10 call minutes this billing period
    When I go to the usage dashboard page
    Then I should see "You have used 80% of your monthly call requests"
    And the call requests meter should be at 80%
    And the call minutes meter should be at 33%

  Scenario: Free user at the limit is offered an upgrade
    Given I am signed in as a Free tier user
    And I have used 5 call requests and 14 call minutes this billing period
    When I go to the usage dashboard page
    Then I should see "You have reached your monthly call request limit"
    And I should see "0 call requests remaining"
    And I should see an "Upgrade to Pro" link

  Scenario: Free user at the limit cannot create another call request
    Given I am signed in as a Free tier user
    And I have used 5 call requests and 14 call minutes this billing period
    And I am creating a new call request
    When I enter "Call Con Edison and ask why my bill doubled"
    And I submit the task
    Then I should see "You have reached your monthly limit of 5 call requests"
    And no call request should be created
    And no new usage should be recorded for me

  Scenario: Free user out of call minutes cannot create another call request
    Given I am signed in as a Free tier user
    And I have used 3 call requests and 30 call minutes this billing period
    And I am creating a new call request
    When I enter "Call Con Edison and ask why my bill doubled"
    And I submit the task
    Then I should see "You have reached your monthly limit of 30 call minutes"
    And no call request should be created
    And no new usage should be recorded for me

  Scenario: Minutes over the limit never show a negative remainder
    Given I am signed in as a Free tier user
    And I have used 3 call requests and 32 call minutes this billing period
    When I go to the usage dashboard page
    Then I should see "32 of 30 call minutes used"
    And I should see "0 call minutes remaining"
    And the call minutes meter should be at 100%

  Scenario: Pro user at the limit is not offered an upgrade
    Given I am signed in as a Pro tier user
    And my Pro billing period started on "November 15, 2026"
    And I have used 100 call requests and 420 call minutes this billing period
    When I go to the usage dashboard page
    Then I should see "You have reached your monthly call request limit"
    And I should not see "Upgrade to Pro"
