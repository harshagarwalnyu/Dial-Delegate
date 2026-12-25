# Feature: User Registration & Account Management

## User Story 1
As an unauthenticated user,
I want to create an account,
So that I can access the application’s call features.

- **Happy path:** Given I provide all required account details in a valid format, when I submit the registration form, then an account is created and I receive confirmation.
- **Happy path:** Given registration succeeds, when I continue to the application, then I can access features available to my account.
- **Sad path:** Given I omit a required field or enter invalid details, when I submit the form, then the system identifies the fields that need correction and does not create an account.
- **Edge path:** Given I try to register with an email address already associated with an account, when I submit the form, then the system explains that the address is already in use and does not create a duplicate account.

## User Story 2
As a registered user, 
I want to sign in to my account,
So that I can access my calls, history, and subscription.

- **Happy path:** Given I enter the correct credentials for an active account, when I submit the sign-in form, then I am authenticated and can access my account.
- **Happy path:** Given I am signed in, when I navigate to my calls, history, or subscription, then I can access the information associated with my account.
- **Sad path:** Given I enter an incorrect email address or password, when I submit the sign-in form, then the system denies access and displays an error.
- **Edge path:** Given I submit the sign-in form with a required field empty, when I try to sign in, then the system identifies the missing field and does not submit the credentials.
## User Story 3
As a registered user, 
I want to manage my account information,
So that my account details remain up to date.

- **Happy path:** Given I am signed in, when I update my account information with valid details and save, then the system stores the changes and displays the updated information.
- **Sad path:** Given I enter invalid or incomplete information, when I try to save my changes, then the system identifies what needs correction and does not save the invalid changes.
- **Edge path:** Given I leave the account information unchanged, when I save, then the system preserves the existing information without creating unintended changes.
- **Edge path:** Given I navigate away without saving my edits, then the existing account information remains unchanged.

# MVC Components
- Models: A User model with account attributes such as name and email, plus secure password credentials. It should validate required fields, email format and uniqueness, and password requirements.
- Views: Registration, sign-in, and account profile/edit pages, including form validation messages and confirmation when account details are updated.
- Controllers: A registration controller to display and process account creation, an authentication controller to handle sign-in and sign-out, and an account controller to display and update the signed-in user’s details. Ensure users can only view or change their own account information.