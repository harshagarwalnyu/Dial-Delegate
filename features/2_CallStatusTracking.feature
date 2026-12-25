Feature: Call Status Tracking
  As an end user
  I want to track the status of my AI-initiated call requests
  So that I can tell whether each task is pending, in progress, completed, cancelled, or failed

  Background:
    Given I am signed in as a user

  # user story 1

  Scenario: User views the status of their own call request
    Given I have a call request "Book a dentist appointment" with status "in_progress"
    When I go to the call request page for "Book a dentist appointment"
    Then I should see "Book a dentist appointment"
    And I should see "In progress"

  @allow-rescue
  Scenario: User with no call requests views a call request
    Given I have no call requests
    When I visit a call request that does not exist
    Then I should see a not found error

  @allow-rescue
  Scenario: User views a call request they do not own
    Given another user has a call request "Cancel gym membership" with status "pending"
    When I go to the call request page for "Cancel gym membership"
    Then I should see a not found error

  Scenario: User views a call request that was cancelled mid-task
    Given I have a call request "Return a package" that was cancelled while in progress
    When I go to the call request page for "Return a package"
    Then I should see "Cancelled"

  # user story 2

  Scenario: User views a list of their call requests
    Given I have a call request "Book a dentist appointment" with status "completed"
    And I have a call request "Cancel gym membership" with status "pending"
    When I go to the call requests page
    Then I should see "Book a dentist appointment"
    And I should see "Cancel gym membership"

  Scenario: User views another user's call requests
    Given another user has a call request "Renew passport" with status "pending"
    When I visit the call requests page for that other user
    Then I should see a not found error

  Scenario: User with no call requests views their list
    Given I have no call requests
    When I go to the call requests page
    Then I should see "You have no call requests"

  Scenario: User with many call requests views a paginated list
    Given I have 30 call requests
    When I go to the call requests page
    Then I should see 25 call requests
    And I should see "Next page"

  # user story 3

  Scenario: User views the timeline of their call request
    Given I have a call request "Book a dentist appointment" with status "completed"
    And the call request "Book a dentist appointment" has these call attempts:
      | start_time       | end_time         | outcome_status |
      | 2026-11-20 10:00 | 2026-11-20 10:05 | connected      |
    When I go to the call request page for "Book a dentist appointment"
    Then I should see "10:00 AM"
    And I should see "10:05 AM"
    And I should see "Connected"

  @allow-rescue
  Scenario: User views the timeline of a call request they do not own
    Given another user has a call request "Cancel gym membership" with status "completed"
    And the call request "Cancel gym membership" has these call attempts:
      | start_time       | end_time         | outcome_status |
      | 2026-11-20 10:00 | 2026-11-20 10:05 | connected      |
    When I go to the call request page for "Cancel gym membership"
    Then I should see a not found error
    And I should not see "Connected"

  Scenario: User views the timeline of a pending call request with no attempts
    Given I have a call request "Renew passport" with status "pending"
    When I go to the call request page for "Renew passport"
    Then I should see "Pending"
    And I should see "No call attempts yet"

  Scenario: User views the timeline of a call request with a failed attempt and a retry
    Given I have a call request "Return a package" with status "completed"
    And the call request "Return a package" has these call attempts:
      | start_time       | end_time         | outcome_status |
      | 2026-11-20 10:00 | 2026-11-20 10:01 | no_answer      |
      | 2026-11-20 14:00 | 2026-11-20 14:06 | connected      |
    When I go to the call request page for "Return a package"
    Then I should see "No answer" before "Connected"
    And I should see "Completed"
