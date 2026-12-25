Feature: User Registration & Account Management
  As a user
  I want to create an account, sign in, and manage my account information
  So that I can securely access and manage the application's call features

  # User Story 1: Create an account

  Scenario: User successfully registers with valid account details
    Given I visit the registration form
    When I enter all required account details in a valid format
    And I submit the registration form
    Then a new account should be created
    And I should receive a registration confirmation

  Scenario: User accesses application features after registration
    Given I have successfully registered an account
    When I continue to the application
    And I sign in using my registered account
    Then I should be able to access the features available to my account

  Scenario: User submits registration with missing or invalid details
    Given I visit the registration form
    When I omit a required field or enter invalid account details
    And I submit the registration form
    Then I should see registration errors identifying the fields that need correction
    And my account should not be created

  Scenario: User attempts to register with an existing email address
    Given an account already exists with my email address
    When I submit the registration form using that email address
    Then I should see a message explaining that the email address is already in use
    And a duplicate account should not be created

  # User Story 2: Sign in to an account

  Scenario: User successfully signs in with valid credentials
    Given I have a registered account
    And I visit the sign-in form
    When I enter the correct email address and password
    And I submit the sign-in form
    Then I should be authenticated
    And I should be able to access my account

  Scenario: Signed-in user accesses account features
    Given I am signed in as a user
    When I navigate to my calls, history, or subscription
    Then I should see the information associated with my account

  Scenario: User attempts to sign in with incorrect credentials
    Given I have a registered account
    And I visit the sign-in form
    When I enter an incorrect email address or password
    And I submit the sign-in form
    Then access should be denied
    And I should see an authentication error message

  Scenario: User submits the sign-in form with missing credentials
    Given I visit the sign-in form
    When I leave a required field empty
    And I attempt to sign in
    Then I should see a validation message identifying the missing fields
    And the sign-in form should remain displayed

  # User Story 3: Manage account information

  Scenario: User successfully updates account information
    Given I am signed in as a user
    And I am on my account profile page
    When I update my account information with valid details
    And I save my changes
    Then the updated information should be stored
    And I should see the updated account information

  Scenario: User attempts to save invalid or incomplete account information
    Given I am signed in as a user
    And I am on my account profile page
    When I enter invalid or incomplete account information
    And I save my changes
    Then I should see account errors identifying the fields that need correction
    And the invalid changes should not be saved

  Scenario: User saves account information without making changes
    Given I am signed in as a user
    And I am on my account profile page
    When I save my account information without changing any fields
    Then my existing account information should be preserved
    And no unintended changes should be made

  Scenario: User navigates away without saving account edits
    Given I am signed in as a user
    And I am editing my account information
    When I navigate away without saving my changes
    Then my existing account information should remain unchanged