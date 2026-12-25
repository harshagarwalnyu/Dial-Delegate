Feature: Service Finder
  As an authenticated user
  I want to find and review businesses or services by name and location
  So that I can identify the intended recipient without knowing its phone number

  Background:
    Given I am signed in as a user

  # ============================================================
  # USER STORY 1: Search for a company or service
  # ============================================================

  Scenario: User successfully searches for a company or service
    Given I open the service finder
    When I enter "Netflix support" as the company or service
    And I enter "New York, NY" as the location
    And I submit the search
    Then the system should return matching businesses

  Scenario: User views identifying information for matching businesses
    Given matching businesses are found
    When the search results are displayed
    Then each result should display its business name
    And each result should display its available phone number

  Scenario: User submits a search without a company or service description
    Given I open the service finder
    When I enter a location without a company or service description
    And I submit the search
    Then I should see a search validation message
    And the search should not be executed

  Scenario: User receives no results for the specified location
    Given I open the service finder
    When I search for "Netflix support" in "Burano, Italy"
    Then no matching businesses are found
    And I should see a message indicating that no matches were found
    And I should be able to revise my search

  # ============================================================
  # USER STORY 2: Review matching businesses and contact details
  # ============================================================

  Scenario: User reviews business names and phone numbers
    Given the search returns one or more businesses
    When I view the search results
    Then each result should display its business name
    And each result should display its available phone number

  Scenario: User distinguishes and selects an individual business
    Given multiple businesses match my search
    When I review the search results
    Then I should be able to distinguish each business
    And I should be able to select an individual business

  Scenario: User encounters a business without an available phone number
    Given a matching business has no available phone number
    When I view its search result
    Then the system should identify the missing phone number
    And I should not be able to select that business for calling

  Scenario: User distinguishes businesses with similar names
    Given multiple search results have the same or similar names
    When I review the search results
    Then each result should display distinguishing details
    And the details should include its phone number

  # ============================================================
  # USER STORY 3: Confirm or correct the selected business
  # ============================================================

  Scenario: User confirms a business with a valid phone number
    Given I have selected a business with a valid phone number
    When I confirm the selected business
    Then the call request should be associated with that business

  Scenario: User changes the selected business before confirmation
    Given I have selected a business
    When I return to the search results
    And I select another business
    Then the updated business selection should be displayed
    And I should be able to confirm the updated selection

  Scenario: User attempts to confirm a business without a valid phone number
    Given I have selected a business without a valid phone number
    When I attempt to confirm the selected business
    Then I should see a message explaining the phone number issue
    And no call record should be created

  Scenario: User does not confirm or cancels the selected business
    Given I have selected a business
    When I do not confirm the selected business or cancel the request
    Then no call record should be created