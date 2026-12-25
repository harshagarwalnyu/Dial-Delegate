Feature: Call Quality Review
  As an employee
  I want to review failed and disputed calls, flag agent mistakes, and resolve disputes
  So that users' problems get fixed and the agent's mistakes are tracked

  # ---------- User Story 1: Review failed and disputed calls ----------

  Scenario: Employee sees only failed and disputed calls in the review queue
    Given I am signed in as an employee
    And a "failed" call to "Comcast" exists
    And a "completed" call to "Delta Airlines" has an open dispute "Agent booked the wrong date"
    And a "completed" call to "Verizon" exists
    When I go to the call review queue page
    Then I should see "Comcast" in the review queue
    And I should see "Delta Airlines" in the review queue
    And I should not see "Verizon" in the review queue

  Scenario: Employee opens a call and reads its transcript
    Given I am signed in as an employee
    And a "failed" call to "Comcast" exists with the transcript "Agent: Hi, I am calling to cancel a subscription."
    When I go to the call review page for "Comcast"
    Then I should see "Agent: Hi, I am calling to cancel a subscription."
    And I should see "failed"
    And I should see "Comcast"

  Scenario: Regular user cannot open the review queue
    Given I am signed in as a user
    When I go to the call review queue page
    Then I should see "You are not authorized to view that page"
    And I should be on the home page

  Scenario: Review queue is empty when no call needs attention
    Given I am signed in as an employee
    And a "completed" call to "Verizon" exists
    When I go to the call review queue page
    Then I should see "No calls need review"
    And the review queue should have no entries

  # ---------- User Story 2: Flag agent mistakes ----------

  Scenario: Employee flags a mistake on a call
    Given I am signed in as an employee
    And a "failed" call to "Comcast" exists
    And I am on the call review page for "Comcast"
    When I select "Wrong information given" from "Mistake category"
    And I fill in "Note" with "Agent gave the customer's old account number"
    And I press "Flag Mistake"
    Then I should see "Mistake flagged"
    And the call to "Comcast" should have 1 mistake flag
    And the flag list should show "Wrong information given" by "Employee Tester"
    And the mistake flag on the call to "Comcast" should have the note "Agent gave the customer's old account number"
    And the flag list should show the note "Agent gave the customer's old account number"

  Scenario: Employee cannot flag a mistake without a category
    Given I am signed in as an employee
    And a "failed" call to "Comcast" exists
    And I am on the call review page for "Comcast"
    When I fill in "Note" with "Something went wrong"
    And I press "Flag Mistake"
    Then I should see "Category can't be blank"
    And the call to "Comcast" should have 0 mistake flags

  Scenario: Employee flags a call that ended before anyone answered
    Given I am signed in as an employee
    And a "failed" call to "Comcast" exists with no transcript
    And I am on the call review page for "Comcast"
    Then I should see "No transcript available"
    When I select "Called the wrong business" from "Mistake category"
    And I press "Flag Mistake"
    Then the call to "Comcast" should have 1 mistake flag

  # ---------- User Story 3: Resolve user disputes ----------

  Scenario: Employee resolves an open dispute
    Given I am signed in as an employee
    And a "completed" call to "Delta Airlines" has an open dispute "Agent booked the wrong date"
    And I am on the call review page for "Delta Airlines"
    When I fill in "Resolution note" with "Rebooked the flight for the correct date"
    And I press "Resolve Dispute"
    Then I should see "Dispute resolved"
    And the dispute for the call to "Delta Airlines" should be resolved by "Employee Tester"
    When I go to the call review queue page
    Then I should not see "Delta Airlines" in the review queue

  Scenario: Employee cannot resolve a dispute without a resolution note
    Given I am signed in as an employee
    And a "completed" call to "Delta Airlines" has an open dispute "Agent booked the wrong date"
    And I am on the call review page for "Delta Airlines"
    When I press "Resolve Dispute"
    Then I should see "Resolution note can't be blank"
    And the dispute for the call to "Delta Airlines" should still be open

  Scenario: Dispute resolved by another employee while the page was open
    Given I am signed in as an employee
    And a "completed" call to "Delta Airlines" has an open dispute "Agent booked the wrong date"
    And I am on the call review page for "Delta Airlines"
    And the resolve form should carry the current version of the dispute for "Delta Airlines"
    And another employee resolves the dispute for "Delta Airlines" with "Refunded the call minutes"
    When I fill in "Resolution note" with "Rebooked the flight"
    And I press "Resolve Dispute"
    Then I should see "This dispute was already resolved"
    And the dispute for the call to "Delta Airlines" should keep the note "Refunded the call minutes"
    And the dispute for the call to "Delta Airlines" should have been saved only once after the page loaded
