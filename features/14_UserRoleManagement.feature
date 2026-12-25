Feature: User & Role Management
  As a platform administrator
  I want to find accounts, assign roles, and suspend or delete accounts
  So that the right people have the right access to the platform

  Background:
    Given these accounts are registered:
      | first_name | last_name | email                | role     | status    |
      | Alice      | Nguyen    | alice@example.com    | user     | active    |
      | Bob        | Martinez  | bob@example.com      | user     | active    |
      | Carla      | Singh     | carla@example.com    | employee | active    |
      | Dev        | Patel     | dev@example.com      | user     | suspended |

  # ---------- User Story 1: View and search user accounts ----------

  Scenario: Admin sees every account with its role and status
    Given I am signed in as an admin
    When I go to the user management page
    Then the users table should list "Alice Nguyen" with "alice@example.com" as "User" and "Active"
    And the users table should list "Carla Singh" with "carla@example.com" as "Employee" and "Active"
    And the users table should list "Dev Patel" with "dev@example.com" as "User" and "Suspended"

  Scenario: Admin searches accounts by part of a name
    Given I am signed in as an admin
    And I am on the user management page
    When I fill in "Search" with "ali"
    And I press "Search"
    Then the users table should have exactly 1 row
    And the users table should include "alice@example.com"
    And the users table should not include "bob@example.com"

  Scenario: Admin searches accounts by part of an email
    Given I am signed in as an admin
    And I am on the user management page
    When I fill in "Search" with "carla@"
    And I press "Search"
    Then the users table should have exactly 1 row
    And the users table should include "carla@example.com"
    And the users table should not include "alice@example.com"
    And the users table should not include "bob@example.com"

  Scenario: Employee cannot open user management
    Given I am signed in as an employee
    When I go to the user management page
    Then I should see "You are not authorized to view that page"
    And I should be on the home page

  Scenario: Search with no matches shows an empty state
    Given I am signed in as an admin
    And I am on the user management page
    When I fill in "Search" with "zzz-no-such-person"
    And I press "Search"
    Then I should see "No users match"
    And the users table should have no rows

  # ---------- User Story 2: Assign roles ----------

  Scenario: Admin promotes a user to employee
    Given I am signed in as an admin
    And I am on the manage page for "bob@example.com"
    When I select "Employee" from "Role"
    And I press "Update Role"
    Then I should see "Role updated"
    And the account "bob@example.com" should have the role "employee"
    When I go to the user management page
    Then the users table should list "Bob Martinez" with "bob@example.com" as "Employee" and "Active"

  Scenario: A role that does not exist is rejected
    Given I am signed in as an admin
    When a role change to "superuser" is submitted for "bob@example.com"
    Then I should see "Role is not included in the list"
    And the account "bob@example.com" should have the role "user"

  Scenario: The last administrator cannot demote themselves
    Given I am signed in as an admin
    And I am on my own manage page
    When I select "User" from "Role"
    And I press "Update Role"
    Then I should see "You cannot remove the last administrator"
    And my account should still have the role "admin"

  # ---------- User Story 3: Suspend, reactivate and delete accounts ----------

  Scenario: Admin suspends an account and that person can no longer sign in
    Given I am signed in as an admin
    And I am on the manage page for "alice@example.com"
    When I press "Suspend"
    Then I should see "Account suspended"
    And the account "alice@example.com" should have the status "suspended"
    When "alice@example.com" tries to sign in
    Then I should see "Your account is suspended"
    And I should not be signed in

  Scenario: Admin reactivates a suspended account
    Given I am signed in as an admin
    And I am on the manage page for "dev@example.com"
    When I press "Reactivate"
    Then I should see "Account reactivated"
    And the account "dev@example.com" should have the status "active"

  Scenario: Delete is refused when the confirmation email does not match
    Given I am signed in as an admin
    And I am on the manage page for "bob@example.com"
    When I fill in "Type the account email to confirm" with "alice@example.com"
    And I press "Delete Account"
    Then I should see "Confirmation does not match"
    And the account "bob@example.com" should still exist

  Scenario: Admin deletes an account after confirming its email
    Given I am signed in as an admin
    And I am on the manage page for "bob@example.com"
    When I fill in "Type the account email to confirm" with "bob@example.com"
    And I press "Delete Account"
    Then I should see "Account deleted"
    And the account "bob@example.com" should no longer exist
    And the users table should not include "bob@example.com"

  Scenario: Admin cannot suspend or delete their own account
    Given I am signed in as an admin
    When I go to my own manage page
    Then I should not see a "Suspend" button
    And I should not see a "Delete Account" button
