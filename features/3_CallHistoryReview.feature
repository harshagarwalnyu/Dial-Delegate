Feature: Call History & Transcript Review
  As an end user
  I want to review the outcomes and transcripts of my past calls
  So that I can see what was accomplished and find details from past conversations

  Background:
    Given I am signed in as a user

  # user story 1

  Scenario Outline: User views the outcome summary of a finished call request
    Given I have a call request "Book a dentist appointment" with status "<status>"
    And the call request "Book a dentist appointment" has the outcome summary "<summary>"
    When I go to the call request page for "Book a dentist appointment"
    Then I should see "<summary>"

    Examples:
      | status    | summary                                         |
      | completed | Appointment booked for Dec 3, 2pm               |
      | failed    | The office was closed for the holidays          |
      | cancelled | Cancelled by user before an appointment was set |

  @allow-rescue
  Scenario: User views the outcome summary of a call request they do not own
    Given another user has a call request "Cancel gym membership" with status "completed"
    And the call request "Cancel gym membership" has the outcome summary "Membership cancelled"
    When I go to the call request page for "Cancel gym membership"
    Then I should see a not found error
    And I should not see "Membership cancelled"

  Scenario Outline: User views a call request that is not finished
    Given I have a call request "Renew passport" with status "<status>"
    When I go to the call request page for "Renew passport"
    Then I should not see an outcome summary

    Examples:
      | status      |
      | pending     |
      | in_progress |

  # user story 2

  Scenario: User views the transcript of a call attempt
    Given I have a call request "Book a dentist appointment" with status "completed"
    And the call request "Book a dentist appointment" has these call attempts:
      | start_time       | end_time         | outcome_status |
      | 2026-11-20 10:00 | 2026-11-20 10:05 | connected      |
    And the attempt at "2026-11-20 10:00" on "Book a dentist appointment" has this transcript:
      | speaker  | text                                 |
      | Agent    | Hi, I would like to book a cleaning. |
      | Business | Sure, does Dec 3 at 2pm work?        |
    When I go to the call request page for "Book a dentist appointment"
    And I follow "View transcript"
    Then I should see "Hi, I would like to book a cleaning." before "Sure, does Dec 3 at 2pm work?"
    And I should see "Agent"
    And I should see "Business"

  @allow-rescue
  Scenario: User views the transcript of a call attempt they do not own
    Given another user has a call request "Cancel gym membership" with status "completed"
    And the call request "Cancel gym membership" has these call attempts:
      | start_time       | end_time         | outcome_status |
      | 2026-11-20 10:00 | 2026-11-20 10:05 | connected      |
    When I go to the transcript page for the attempt at "2026-11-20 10:00" on "Cancel gym membership"
    Then I should see a not found error

  Scenario: User views the transcript of a call attempt with no answer
    Given I have a call request "Renew passport" with status "in_progress"
    And the call request "Renew passport" has these call attempts:
      | start_time       | end_time         | outcome_status |
      | 2026-11-20 10:00 | 2026-11-20 10:01 | no_answer      |
    When I go to the call request page for "Renew passport"
    And I follow "View transcript"
    Then I should see "No transcript available"

  Scenario: User views the transcripts of a failed attempt and its retry
    Given I have a call request "Return a package" with status "completed"
    And the call request "Return a package" has these call attempts:
      | start_time       | end_time         | outcome_status |
      | 2026-11-20 10:00 | 2026-11-20 10:01 | voicemail      |
      | 2026-11-20 14:00 | 2026-11-20 14:06 | connected      |
    And the attempt at "2026-11-20 10:00" on "Return a package" has this transcript:
      | speaker  | text                    |
      | Business | Please leave a message. |
    And the attempt at "2026-11-20 14:00" on "Return a package" has this transcript:
      | speaker  | text                          |
      | Business | Returns desk, how can I help? |
    When I go to the transcript page for the attempt at "2026-11-20 10:00" on "Return a package"
    Then I should see "Please leave a message."
    And I should not see "Returns desk, how can I help?"
    When I go to the transcript page for the attempt at "2026-11-20 14:00" on "Return a package"
    Then I should see "Returns desk, how can I help?"
    And I should not see "Please leave a message."

  # user story 3

  Scenario: User searches their call requests by a keyword in a transcript
    Given I have a call request "Book a dentist appointment" with status "completed"
    And the call request "Book a dentist appointment" has a transcript containing "CONF-12345"
    And I have a call request "Cancel gym membership" with status "completed"
    When I go to the call requests page
    And I fill in "Search" with "CONF-12345"
    And I press "Search"
    Then I should see "Book a dentist appointment"
    And I should not see "Cancel gym membership"

  Scenario: User searches for a keyword that matches none of their call requests
    Given I have a call request "Book a dentist appointment" with status "completed"
    When I go to the call requests page
    And I fill in "Search" with "XYZ-99999"
    And I press "Search"
    Then I should see "No call requests match"
    And I should not see "Book a dentist appointment"

  Scenario: User searches for a keyword that only appears in another user's transcript
    Given another user has a call request "Cancel gym membership" with status "completed"
    And the call request "Cancel gym membership" has a transcript containing "CONF-12345"
    When I go to the call requests page
    And I fill in "Search" with "CONF-12345"
    And I press "Search"
    Then I should see "No call requests match"
    And I should not see "Cancel gym membership"

  Scenario: User submits a blank search
    Given I have a call request "Book a dentist appointment" with status "completed"
    And I have a call request "Cancel gym membership" with status "pending"
    When I go to the call requests page
    And I press "Search"
    Then I should see "Book a dentist appointment"
    And I should see "Cancel gym membership"
