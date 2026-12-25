Feature: AI Call Task Delegation
  As an authenticated user
  I want to delegate subscription-related tasks to an AI agent
  So that the agent can handle phone calls on my behalf

  Background:
    Given I am signed in as a user

  # User Story 1: Describe a task in plain language

  Scenario: User successfully submits a subscription-related task
    Given I am creating a new call request
    When I enter "Call Netflix and cancel my Premium subscription"
    And I submit the task
    Then a call request should be created
    And the request should contain my task description
    And I should see a confirmation message

  Scenario: User submits a task containing specific subscription details
    Given I am creating a new call request
    When I enter "Cancel my Netflix Premium subscription before December 15, renewal confirmation number ABC123"
    And I submit the task
    Then the call request should preserve the date "December 15"
    And the call request should preserve the subscription plan "Premium"
    And the call request should preserve the confirmation number "ABC123"

  Scenario: User cannot submit an empty task description
    Given I am creating a new call request
    When I enter an empty task description
    And I submit the task
    Then I should see a validation message
    And no call request should be created

  Scenario: User submits a task containing special characters
    Given I am creating a new call request
    When I enter a description containing Unicode characters, punctuation, and line breaks
    And I submit the task
    Then a call request should be created
    And the original description should be preserved without corruption

  # User Story 2: Review and confirm call details

  Scenario: User reviews AI-prepared call details
    Given I have submitted a call request
    And the AI has prepared the call details
    When I review the prepared request
    Then I should see the interpreted task
    And I should see the selected subscription provider
    And I should see the relevant subscription details
    And the call should not have started

  Scenario: User corrects misunderstood call details
    Given I have submitted a call request
    And the AI has prepared the call details
    When I review the prepared request
    And I correct the misunderstood information
    And I confirm the updated details
    Then the updated details should be saved
    And the updated details should be used for the call

  Scenario: User cannot confirm a request with invalid details
    Given I have submitted a call request
    And required call details are missing or invalid
    When I attempt to confirm the request
    Then I should see validation messages identifying the required corrections
    And the call should not have started

  Scenario: User leaves the review without confirming
    Given I have submitted a call request
    And the AI has prepared the call details
    When I leave the review or cancel the request
    Then the call should not have started

  # User Story 3: Select a target for the call

  Scenario: User successfully selects a subscription provider
    Given eligible subscription providers are available
    And I am creating a new call request
    When I select a subscription provider
    And I enter "Cancel my Netflix subscription"
    And I submit the task
    Then the call request should be created
    And the request should be associated with the selected provider

  Scenario: User reviews subscription provider information before selecting
    Given eligible subscription providers are available
    When I review a subscription provider
    Then I should see its business name
    And I should see its phone number

  Scenario: User cannot submit a request without an eligible subscription provider
    Given I am creating a new call request
    And no eligible subscription providers are available
    When I attempt to find or select a provider
    Then I should see a message indicating that no eligible provider was found
    And no call request should be created

  Scenario: User selects the correct provider among duplicate names
    Given multiple eligible providers have the same name
    When I select a provider using its distinguishing details
    And I enter "Cancel my Netflix subscription"
    And I submit the task
    Then the call request should be associated with the exact selected provider
    And it should not be associated with another matching provider