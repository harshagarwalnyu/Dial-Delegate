@call_calendar_scheduling
Feature: Calendar-Synced Call Scheduling
  As a Pro user
  I want to schedule calls around my calendar
  So that calls happen at a time that works for me

  Background:
    Given I am signed in as a user
    And my calendar scheduling account is on the "pro" plan

  # User Story 1: Find an available time

  Scenario: A free calendar slot is offered
    Given I have a call request with a connected scheduling calendar
    When I open calendar scheduling for my request
    Then I should see an available calendar slot at "15:00"

  Scenario: A slot overlapping an event is unavailable
    Given I have a call request with a connected scheduling calendar
    And my scheduling calendar is busy from "15:00" to "15:30"
    When I open calendar scheduling for my request
    Then I should not see an available calendar slot at "15:00"

  Scenario: A slot starting when another event ends is available
    Given I have a call request with a connected scheduling calendar
    And my scheduling calendar is busy from "14:30" to "15:00"
    When I open calendar scheduling for my request
    Then I should see an available calendar slot at "15:00"

  # User Story 2: Book a call

  Scenario: User books an available slot
    Given I have a call request with a connected scheduling calendar
    When I open calendar scheduling for my request
    And I choose the calendar slot at "15:00"
    And I press "Schedule call"
    Then I should see "Call scheduled"
    And the call request should be scheduled at "15:00"
    And my scheduling calendar should have 1 created event
    And the call request should be linked to the created calendar event
    And the created calendar event should run from "15:00" to "15:30"

  Scenario: A slot that becomes busy before confirmation cannot be booked
    Given I have a call request with a connected scheduling calendar
    When I open calendar scheduling for my request
    And I choose the calendar slot at "15:00"
    And my scheduling calendar becomes busy from "15:00" to "15:30"
    And I press "Schedule call"
    Then I should see "That time is no longer available"
    And the call request should remain unscheduled
    And my scheduling calendar should have 0 created events

  Scenario: A provider error leaves the request unscheduled
    Given I have a call request with a connected scheduling calendar
    And the scheduling calendar provider cannot create events
    When I open calendar scheduling for my request
    And I choose the calendar slot at "15:00"
    And I press "Schedule call"
    Then I should see "Calendar unavailable. Try again."
    And the call request should remain unscheduled
    And my scheduling calendar should have 0 created events

  # User Story 3: Keep my schedule in sync

  Scenario: A moved calendar event updates the call request
    Given I have a call request already synced at "15:00"
    When the scheduling provider moves the linked event to "16:00"
    And I reopen my scheduled call request
    Then the call request should be scheduled at "16:00"
    And I should see "4:00 PM"

  Scenario: A Pro user without a connection is prompted to connect
    Given I have an unscheduled call request without a connected calendar
    When I open calendar scheduling for my request
    Then I should see a "Connect calendar" link for scheduling
    And I should not see a "Schedule call" button

  Scenario: A Free user is prompted to upgrade
    Given my calendar scheduling account is on the "free" plan
    And I have an unscheduled call request without a connected calendar
    When I open calendar scheduling for my request
    Then I should see an "Upgrade to Pro" link for scheduling
    And I should not see a "Schedule call" button

  Scenario: A read-only calendar connection needs booking permission
    Given I have a call request with a read-only scheduling calendar
    When I open calendar scheduling for my request
    Then I should see a "Grant booking permission" link for scheduling
    And I should not see a "Schedule call" button
    And my scheduling calendar should have 0 created events

  @allow-rescue
  Scenario: A user cannot open another user's scheduling page
    Given I have a call request with a connected scheduling calendar
    And another user owns the call request
    When I open calendar scheduling for the call request
    Then the calendar scheduling page should return 404
    And the call request should remain unscheduled
    And my scheduling calendar should have 0 created events