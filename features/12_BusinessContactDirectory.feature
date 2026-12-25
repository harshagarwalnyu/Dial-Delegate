Feature: Business Contact Directory Management
  As an employee or platform administrator
  I want to add, correct, and remove businesses in the shared contact directory
  So that the Service Finder gives users accurate businesses and the agent calls the right numbers

  # Phone numbers are stored in E.164 format ("+18007526633") and shown in
  # US format ("(800) 752-6633"). Regular users still see businesses through
  # the call request form (feature 0); the staff directory lives under /staff.

  # ---------- User Story 1: Add a business to the directory ----------

  Scenario Outline: Staff member adds a new business
    Given I am signed in as an <role>
    And I am on the new business page
    When I fill in "Business name" with "Con Edison"
    And I fill in "Phone number" with "(800) 752-6633"
    And I fill in "Category" with "Utilities"
    And I fill in "Location" with "New York, NY"
    And I press "Create Business"
    Then I should see "Business contact was successfully created."
    And I should be on the business directory page
    And the business directory should list "Con Edison" with the phone number "(800) 752-6633"
    And the business "Con Edison" should be saved with the phone number "+18007526633"

    Examples:
      | role     |
      | employee |
      | admin    |

  Scenario Outline: Staff member submits a business with missing or invalid details
    Given I am signed in as an employee
    And I am on the new business page
    When I fill in "Business name" with "<name>"
    And I fill in "Phone number" with "<phone>"
    And I fill in "Category" with "<category>"
    And I press "Create Business"
    Then I should see "<error>"
    And no business contact should be saved

    Examples:
      | name       | phone          | category  | error                                         |
      |            | (800) 752-6633 | Utilities | Business name can't be blank                  |
      | Con Edison | 12345          | Utilities | Phone number is not a valid US phone number   |
      | Con Edison | (800) 752-6633 |           | Category can't be blank                       |

  Scenario: Regular user cannot open the business directory
    Given I am signed in as a user
    When I go to the business directory page
    Then I should see "You are not authorized to view that page"
    And I should be on the home page

  Scenario: The same phone number written differently is caught as a duplicate
    Given the following business contacts exist:
      | business_name | phone_number | category  | location     |
      | Con Edison    | +18007526633 | Utilities | New York, NY |
    And I am signed in as an employee
    And I am on the new business page
    When I fill in "Business name" with "ConEd"
    And I fill in "Phone number" with "800.752.6633"
    And I fill in "Category" with "Utilities"
    And I press "Create Business"
    Then I should see "Phone number is already used by Con Edison"
    And there should be only 1 business contact with the phone number "+18007526633"

  # ---------- User Story 2: Correct a business's details ----------

  Scenario: Employee corrects a business's phone number
    Given the following business contacts exist:
      | business_name | phone_number | category | location     |
      | Comcast       | +18002662278 | Telecom  | New York, NY |
    And I am signed in as an employee
    And I am on the edit page for "Comcast"
    When I fill in "Phone number" with "(800) 934-6489"
    And I press "Update Business"
    Then I should see "Business contact was successfully updated."
    And the business directory should list "Comcast" with the phone number "(800) 934-6489"
    And the business "Comcast" should be saved with the phone number "+18009346489"

  Scenario: Changing a business is recorded in the audit log
    Given the following business contacts exist:
      | business_name | phone_number | category | location     |
      | Comcast       | +18002662278 | Telecom  | New York, NY |
    And I am signed in as an employee
    And I am on the edit page for "Comcast"
    When I fill in "Phone number" with "(800) 934-6489"
    And I press "Update Business"
    Then an audit log entry should record that I changed the phone number of "Comcast" from "+18002662278" to "+18009346489"

  Scenario: Employee cannot save a business without a name
    Given the following business contacts exist:
      | business_name | phone_number | category | location     |
      | Comcast       | +18002662278 | Telecom  | New York, NY |
    And I am signed in as an employee
    And I am on the edit page for "Comcast"
    When I fill in "Business name" with ""
    And I press "Update Business"
    Then I should see "Business name can't be blank"
    And the business "Comcast" should still be saved in the directory

  Scenario: Call statistics cannot be edited and survive an update
    Given the following business contacts exist:
      | business_name | phone_number | category | location     |
      | Comcast       | +18002662278 | Telecom  | New York, NY |
    And the business "Comcast" has an average hold time of 9 minutes and was last called on "November 20, 2026"
    And I am signed in as an employee
    And I am on the edit page for "Comcast"
    Then the form should not let me edit the call statistics
    When I fill in "Category" with "Internet and cable"
    And I press "Update Business"
    Then the business "Comcast" should still have an average hold time of 9 minutes and a last called date of "November 20, 2026"

  # ---------- User Story 3: Remove a business from the directory ----------

  Scenario: Employee deletes a business that was never called
    Given the following business contacts exist:
      | business_name | phone_number | category  | location     |
      | Con Edison    | +18007526633 | Utilities | New York, NY |
    And I am signed in as an employee
    And I am on the business directory page
    When I press "Delete" for "Con Edison"
    Then I should see "Business contact was successfully deleted."
    And the business directory should not list "Con Edison"
    And the business "Con Edison" should no longer exist

  Scenario: A business with call history is archived instead of deleted
    Given the following business contacts exist:
      | business_name | phone_number | category | location     |
      | Comcast       | +18002662278 | Telecom  | New York, NY |
    And the business "Comcast" has call history
    And I am signed in as an employee
    And I am on the business directory page
    When I press "Delete" for "Comcast"
    Then I should see "Comcast has call history, so it was archived instead of deleted."
    And the business directory should not list "Comcast"
    And the business "Comcast" should be archived with its call history kept
    And "Comcast" should not be offered as a provider for new call requests

  Scenario: Staff are asked to confirm which business they are removing
    Given the following business contacts exist:
      | business_name | phone_number | category  | location     |
      | Con Edison    | +18007526633 | Utilities | New York, NY |
    And I am signed in as an employee
    When I am on the business directory page
    Then pressing "Delete" for "Con Edison" should first ask "Remove Con Edison from the business directory?"

  Scenario: A business archived while a user has the call request form open cannot be picked
    Given the following business contacts exist:
      | business_name | phone_number | category | location     |
      | Comcast       | +18002662278 | Telecom  | New York, NY |
    And I am signed in as a user
    And I am on the new call request page
    When I fill in "Task description" with "Ask why my bill went up"
    And I select "Comcast" from "Subscription provider"
    And staff archive the business "Comcast"
    And I press "Submit Task"
    Then I should see "Business is no longer available"
    And no call request should be saved for "Comcast"

  Scenario: Regular user cannot delete a business by sending a request directly
    Given the following business contacts exist:
      | business_name | phone_number | category | location     |
      | Comcast       | +18002662278 | Telecom  | New York, NY |
    And I am signed in as a user
    When I send a request to delete the business "Comcast"
    Then I should see "You are not authorized to view that page"
    And the business "Comcast" should still be saved in the directory
