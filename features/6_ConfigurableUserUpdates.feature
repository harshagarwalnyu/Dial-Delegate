Feature: Configurable User Updates
  As a user
  I want to choose which call alerts and recaps I receive
  So that I can keep up with my calls on my schedule

  Background:
    Given I am signed in as a user

  # User Story 1: Save update preferences

  Scenario: User enables completed-call alerts
    Given my completed-call alerts are disabled
    When I open my update preferences
    And I check "Completed calls"
    And I press "Save preferences"
    And I open my update preferences
    Then the update preference "Completed calls" should be checked

  Scenario: User disables failed-call alerts
    Given my failed-call alerts are enabled
    When I open my update preferences
    And I uncheck "Failed calls"
    And I press "Save preferences"
    And I open my update preferences
    Then the update preference "Failed calls" should be unchecked

  Scenario: User leaves without saving changes
    Given my completed-call alerts are enabled
    When I open my update preferences
    And I uncheck "Completed calls"
    And I open my call updates inbox
    And I open my update preferences
    Then the update preference "Completed calls" should be checked

  Scenario: An unsupported recap frequency is rejected
    Given my call recap frequency is "weekly"
    When I submit an unsupported recap frequency
    Then the update preferences request should return 422
    When I open my update preferences
    Then "Weekly" should be selected for call recap frequency

  # User Story 2: Receive the updates I enabled

  Scenario: Completed call creates an enabled alert
    Given my completed-call alerts are enabled
    And I have a finished call called "Book a table" with outcome "completed"
    When the finished call is processed for user updates
    And I open my call updates inbox
    Then I should see "Book a table — Completed"

  Scenario: Failed call is omitted when its alerts are disabled
    Given my failed-call alerts are disabled
    And my completed-call alerts are enabled
    And I have a finished call called "Check an order" with outcome "failed"
    When the finished call is processed for user updates
    Given I have a finished call called "Book a table" with outcome "completed"
    When the finished call is processed for user updates
    And I open my call updates inbox
    Then I should see "Book a table — Completed"
    And I should not see "Check an order — Failed"

  Scenario: Duplicate completion event creates one update
    Given my completed-call alerts are enabled
    And I have a finished call called "Change a booking" with outcome "completed"
    When the finished call is processed for user updates
    And the finished call is processed for user updates
    And I open my call updates inbox
    Then the call update "Change a booking — Completed" should appear once

  Scenario: My inbox excludes another user's completed-call alert
    Given my completed-call alerts are enabled
    And I have a finished call called "Book my table" with outcome "completed"
    And another user has a completed call called "Confirm their appointment" with alerts enabled
    When the finished call is processed for user updates
    And the other user's completed call is processed for user updates
    Then the other user should have a call update
    When I open my call updates inbox
    Then I should see "Book my table — Completed"
    And I should not see "Confirm their appointment — Completed"

  # User Story 3: Choose recap frequency

  Scenario: User saves weekly recap frequency
    Given my call recap frequency is "off"
    When I open my update preferences
    And I select "Weekly" from "Recap frequency"
    And I press "Save preferences"
    And I open my update preferences
    Then "Weekly" should be selected for call recap frequency

   Scenario: Weekly recap includes only calls before the weekly cutoff
    Given my call recap frequency is "weekly"
    And I have a finished call called "Confirm appointment" with outcome "completed"
    And I have a completed call called "Check this week's order" just after the weekly cutoff
    When the previous week's call recap is processed
    And I open my call updates inbox
    Then I should see "Weekly call recap"
    And I should see "Confirm appointment"
    And I should not see "Check this week's order"

  Scenario: Recaps are suppressed when turned off
    Given my call recap frequency is "off"
    And my completed-call alerts are enabled
    And I have a finished call called "Confirm appointment" with outcome "completed"
    When the finished call is processed for user updates
    And the previous week's call recap is processed
    And I open my call updates inbox
    Then I should see "Confirm appointment — Completed"
    And I should not see "Weekly call recap"