Feature: Subscription & Billing Management
  As a signed-in user
  I want to view my plan, upgrade to Pro through Stripe, and cancel or resume my Pro plan
  So that I only pay for the calls and features I actually need

  # Stripe runs in test mode and is the source of truth: a user's tier only
  # changes when a signed Stripe webhook confirms it. The steps swap in a fake
  # Stripe client, so no request leaves the test run.

  # ---------- User Story 1: View my current plan ----------

  Scenario: Free user sees their plan and how it compares with Pro
    Given I am signed in as a Free tier user
    When I go to the subscription page
    Then I should see "Current plan: Free"
    And the current plan should include 5 call requests and 30 call minutes per month
    And the Pro plan should be offered at "$15.00 / month"
    And I should see a "Upgrade to Pro" button

  Scenario: Pro user sees their price, status and renewal date
    Given I am signed in as a Pro tier user
    And my Pro subscription renews on "December 15, 2026"
    When I go to the subscription page
    Then I should see "Current plan: Pro"
    And I should see "$15.00 / month"
    And I should see "Active"
    And I should see "Renews on December 15, 2026"
    And I should see a "Cancel Subscription" button
    And I should not see a "Upgrade to Pro" button

  Scenario: Visitor who is not signed in is sent to sign in
    Given I am not signed in
    When I go to the subscription page
    Then I should be on the sign in page
    And I should see "Please sign in"

  Scenario: Pro user whose last payment failed is asked to update their card
    Given I am signed in as a Pro tier user
    And my Pro subscription renews on "December 15, 2026"
    But my last Pro payment failed
    When I go to the subscription page
    Then I should see "Your last payment failed"
    And I should see a "Update Payment Method" button
    And I should see "Current plan: Pro"

  # ---------- User Story 2: Upgrade from Free to Pro ----------

  Scenario: Free user upgrades to Pro and Stripe confirms the payment
    Given I am signed in as a Free tier user
    And Stripe Checkout will complete the payment
    And I am on the subscription page
    When I press "Upgrade to Pro"
    Then a Stripe Checkout session should have been created for the Pro plan
    And I should see "Thanks! We are confirming your payment with Stripe."
    And my subscription tier should be "free"
    When Stripe confirms my Pro subscription renewing on "December 15, 2026"
    Then my subscription tier should be "pro"
    When I go to the subscription page
    Then I should see "Current plan: Pro"
    And I should see "Renews on December 15, 2026"

  Scenario: Upgrade whose first payment needs extra confirmation becomes Pro once Stripe confirms it
    Given I am signed in as a Free tier user
    When Stripe reports my new Pro subscription is waiting for payment confirmation
    Then my subscription tier should be "free"
    When Stripe confirms my Pro subscription renewing on "December 15, 2026"
    Then my subscription tier should be "pro"
    When I go to the subscription page
    Then I should see "Current plan: Pro"

  Scenario: Free user upgrades with a valid discount code
    Given I am signed in as a Free tier user
    And Stripe accepts the discount code "STUDENT20" for 20% off
    And Stripe Checkout will complete the payment
    And I am on the subscription page
    When I fill in "Discount code" with "STUDENT20"
    And I press "Upgrade to Pro"
    Then a Stripe Checkout session should have been created with the discount code "STUDENT20"
    When Stripe confirms my Pro subscription renewing on "December 15, 2026" with the discount code "STUDENT20"
    And I go to the subscription page
    Then I should see "$12.00 / month"
    And I should see "Discount STUDENT20 applied"

  Scenario: Free user cancels on the Stripe Checkout page
    Given I am signed in as a Free tier user
    And Stripe Checkout will be canceled by the user
    And I am on the subscription page
    When I press "Upgrade to Pro"
    Then I should be on the subscription page
    And I should see "Upgrade canceled. You are still on the Free plan."
    And my subscription tier should be "free"

  Scenario: Free user enters a discount code that Stripe does not recognise
    Given I am signed in as a Free tier user
    And Stripe Checkout will complete the payment
    And I am on the subscription page
    When I fill in "Discount code" with "FAKECODE"
    And I press "Upgrade to Pro"
    Then I should see "Discount code FAKECODE is invalid or expired"
    And no Stripe Checkout session should have been created
    And I should be on the subscription page
    And my subscription tier should be "free"

  Scenario: A webhook with an invalid Stripe signature is rejected
    Given I am signed in as a Free tier user
    When a forged Stripe webhook claims my Pro subscription was created
    Then the webhook should be rejected with status 400
    And my subscription tier should be "free"

  Scenario: User cannot upgrade themselves by editing their own account
    Given I am signed in as a Free tier user
    When I update my account with the first name "Jordan" and the subscription tier "pro" in the same request
    Then my first name should be "Jordan"
    And my subscription tier should be "free"

  Scenario: Pro user cannot start a second checkout
    Given I am signed in as a Pro tier user
    And my Pro subscription renews on "December 15, 2026"
    And Stripe Checkout will complete the payment
    When I send a checkout request for the Pro plan directly
    Then I should see "You are already on the Pro plan"
    And no Stripe Checkout session should have been created

  Scenario: Free user cannot start a second checkout while the first is still being set up
    Given I am signed in as a Free tier user
    And a checkout for me is already being set up in another tab
    And I am on the subscription page
    When I press "Upgrade to Pro"
    Then I should see "Your checkout is already being set up in another tab. Please try again in a moment."
    And no Stripe Checkout session should have been created

  Scenario: A second subscription from two checkouts that raced is canceled and refunded
    Given I am signed in as a Pro tier user
    And my Pro subscription renews on "December 15, 2026"
    When Stripe reports a second Pro subscription for me
    Then Stripe should have been asked to cancel and refund that second subscription
    And my subscription tier should be "pro"

  Scenario: Free user who already paid in another tab cannot start a second checkout
    Given I am signed in as a Free tier user
    And I already paid for Pro in another tab but Stripe has not confirmed it yet
    And I am on the subscription page
    When I press "Upgrade to Pro"
    Then I should see "You already have a Pro subscription. It can take a minute to show up here."
    And no Stripe Checkout session should have been created

  # ---------- User Story 3: Cancel or resume my Pro plan ----------

  Scenario: Pro user cancels and keeps Pro until the end of the billing period
    Given I am signed in as a Pro tier user
    And my Pro subscription renews on "December 15, 2026"
    And Stripe is available
    And I am on the subscription page
    When I press "Cancel Subscription"
    Then Stripe should have been asked to cancel my subscription at the end of the billing period
    And I should see "Your Pro plan will end on December 15, 2026"
    And I should see "Current plan: Pro"
    And I should see a "Resume Pro" button
    And my subscription tier should be "pro"

  Scenario: Pro user resumes a plan that was set to end
    Given I am signed in as a Pro tier user
    And my Pro subscription renews on "December 15, 2026"
    But my Pro subscription is set to end at the end of the billing period
    And Stripe is available
    And I am on the subscription page
    When I press "Resume Pro"
    Then Stripe should have been asked to resume my subscription
    And I should see "Your Pro plan will renew on December 15, 2026"
    And I should see a "Cancel Subscription" button

  Scenario: Pro plan ends and the user is moved back to Free
    Given I am signed in as a Pro tier user
    And my Pro subscription renews on "December 15, 2026"
    But my Pro subscription is set to end at the end of the billing period
    When Stripe reports that my subscription has ended
    Then my subscription tier should be "free"
    When I go to the subscription page
    Then I should see "Current plan: Free"
    And I should see a "Upgrade to Pro" button

  Scenario: An older Stripe update that arrives after the plan ended does not bring Pro back
    Given I am signed in as a Pro tier user
    And my Pro subscription renews on "December 15, 2026"
    When Stripe reports that my subscription has ended
    And an older Stripe update saying my subscription is active arrives late
    Then my subscription tier should be "free"
    When I go to the subscription page
    Then I should see "Current plan: Free"

  Scenario: Stripe is unreachable when the user tries to cancel
    Given I am signed in as a Pro tier user
    And my Pro subscription renews on "December 15, 2026"
    And Stripe is unavailable
    And I am on the subscription page
    When I press "Cancel Subscription"
    Then I should see "We could not reach Stripe. Your subscription was not changed."
    And my Pro subscription should still be set to renew
    And I should see "Renews on December 15, 2026"

  Scenario: A retried Stripe webhook is only applied once
    Given I am signed in as a Free tier user
    When Stripe delivers the same Pro subscription confirmation twice
    Then my subscription tier should be "pro"
    And I should have exactly 1 subscription record
