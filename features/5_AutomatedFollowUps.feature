Feature: Automated Follow Ups
  As an end user
  I want the AI agent to automatically follow up when a call attempt fails
  So that my request keeps moving toward completion without me starting each call

  Background:
    Given I am signed in as a Pro user

  # user story 1

  Scenario: Failed call attempt schedules a follow-up
    Given I have a call request "Book a dentist appointment" with status "in_progress"
    And the verified follow-up date is "2026-11-21 10:00"
    When a call attempt for the call request "Book a dentist appointment" ends with outcome "no_answer"
    Then the call request "Book a dentist appointment" should have a follow-up scheduled at "2026-11-21 10:00"
    And the call request "Book a dentist appointment" should have status "in_progress"

  Scenario: Call attempt that completes the request schedules no follow-up
    Given I have a call request "Cancel gym membership" with status "in_progress"
    When a call attempt for the call request "Cancel gym membership" ends with outcome "connected" and completes the request
    Then the call request "Cancel gym membership" should have no follow-ups

  Scenario: Free tier user's failed call attempt schedules no follow-up
    Given my plan is "free"
    And I have a call request "Renew passport" with status "in_progress"
    When a call attempt for the call request "Renew passport" ends with outcome "no_answer"
    Then the call request "Renew passport" should have no follow-ups

  Scenario: Another follow-up is not scheduled while the first follow-up call is in progress
    Given I have a call request "Return a package" with status "in_progress"
    And the call request "Return a package" has a follow-up call in progress from a "no_answer" attempt
    When the system tries to schedule another follow-up from that "no_answer" attempt
    Then the call request "Return a package" should have 1 follow-up
    And the follow-up call for the call request "Return a package" should still be in progress

  # user story 2

  Scenario: Scheduled follow-up is placed at its scheduled time
    Given I have a call request "Book a dentist appointment" with status "in_progress"
    And the call request "Book a dentist appointment" has a follow-up scheduled at "2026-11-21 10:00"
    When the scheduler runs at "2026-11-21 10:00"
    Then 1 call attempt should be placed for the call request "Book a dentist appointment"
    And the follow-up for the call request "Book a dentist appointment" should have status "placed"

  Scenario: Follow-up scheduled in the future is not placed
    Given I have a call request "Cancel gym membership" with status "in_progress"
    And the call request "Cancel gym membership" has a follow-up scheduled at "2026-11-22 10:00"
    When the scheduler runs at "2026-11-21 10:00"
    Then 0 call attempts should be placed for the call request "Cancel gym membership"
    And the follow-up for the call request "Cancel gym membership" should have status "scheduled"

  Scenario: Failed follow-up call schedules another follow-up
    Given I have a call request "Renew passport" with status "in_progress"
    And the call request "Renew passport" has a follow-up call in progress from a "no_answer" attempt
    And the call request "Renew passport" has attempts remaining
    When the follow-up call for the call request "Renew passport" ends with outcome "voicemail"
    Then the call request "Renew passport" should have 2 follow-ups
    And the call request "Renew passport" should have status "in_progress"

  Scenario: Overdue follow-up is placed exactly once
    Given I have a call request "Return a package" with status "in_progress"
    And the call request "Return a package" has a follow-up scheduled at "2026-11-21 10:00"
    When the scheduler runs at "2026-11-21 13:00"
    And the scheduler runs at "2026-11-21 14:00"
    Then 1 call attempt should be placed for the call request "Return a package"
    And the follow-up for the call request "Return a package" should have status "placed"

  # user story 3

  Scenario: Follow-up call that completes the request stops follow-ups
    Given I have a call request "Book a dentist appointment" with status "in_progress"
    And the call request "Book a dentist appointment" has a follow-up call in progress from a "no_answer" attempt
    When the follow-up call for the call request "Book a dentist appointment" ends with outcome "connected" and completes the request
    Then the call request "Book a dentist appointment" should have status "completed"
    And the call request "Book a dentist appointment" should have 1 follow-up

  Scenario: Scheduled follow-up for a cancelled request is not placed
    Given I have a call request "Cancel gym membership" with status "in_progress"
    And the call request "Cancel gym membership" has a follow-up scheduled at "2026-11-21 10:00"
    And the call request "Cancel gym membership" has been cancelled
    When the scheduler runs at "2026-11-21 10:00"
    Then 0 call attempts should be placed for the call request "Cancel gym membership"
    And the call request "Cancel gym membership" should have status "cancelled"

  Scenario: Last allowed call attempt fails
    Given I have a call request "Renew passport" with status "in_progress"
    And the call request "Renew passport" has 1 attempt remaining
    When a call attempt for the call request "Renew passport" ends with outcome "no_answer"
    Then the call request "Renew passport" should have no follow-ups
    And the call request "Renew passport" should have status "failed"

  Scenario: Request cancelled during a follow-up call schedules no new follow-up
    Given I have a call request "Return a package" with status "in_progress"
    And the call request "Return a package" has a follow-up call in progress from a "no_answer" attempt
    And the call request "Return a package" has been cancelled
    When the follow-up call for the call request "Return a package" ends with outcome "no_answer"
    Then the call request "Return a package" should have 1 follow-up
    And the call request "Return a package" should have status "cancelled"
