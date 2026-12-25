@live_transcript_browser
Feature: Real-Time Call Transcription
  As a Pro user
  I want to read my call's transcript live
  So that I can follow the conversation as it happens

  Background:
    Given I am signed in as a user
    And my live transcription account is on the "pro" plan

  # User Story 1: Follow a call live

  Scenario: In-progress call initially has no speech
    Given I have an in-progress call for live transcription
    When I open the live transcript
    Then I should see "Waiting for speech"

  @javascript
  Scenario: Speech appears without a page refresh
    Given I have an in-progress call for live transcription
    When I open the live transcript
    And the transcription service publishes segment 1 from "Agent" saying "Thanks for taking my call."
    Then I should see the live transcript line "Agent: Thanks for taking my call." once

  @javascript
  Scenario: Repeated delivery does not duplicate speech
    Given I have an in-progress call for live transcription
    When I open the live transcript
    And the transcription service publishes segment 1 from "Agent" saying "Hello."
    And the transcription service publishes segment 1 from "Agent" saying "Hello."
    And the transcription service publishes segment 2 from "Business" saying "How can I help?"
    Then the live transcript should show "Agent: Hello." before "Business: How can I help?"
    And I should see the live transcript line "Agent: Hello." once

  # User Story 2: Understand the conversation

  @javascript
  Scenario: Two speakers appear in conversation order
    Given I have an in-progress call for live transcription
    When I open the live transcript
    And the transcription service publishes segment 1 from "Agent" saying "Can we reschedule?"
    And the transcription service publishes segment 2 from "Business" saying "Yes, Friday works."
    Then the live transcript should show "Agent: Can we reschedule?" before "Business: Yes, Friday works."

  @javascript
  Scenario: A late segment appears in the right position
    Given I have an in-progress call for live transcription
    When I open the live transcript
    And the transcription service publishes segment 2 from "Business" saying "Friday works."
    And the transcription service publishes segment 1 from "Agent" saying "What day works?"
    Then the live transcript should show "Agent: What day works?" before "Business: Friday works."

  Scenario: A completed call still shows its saved transcript
    Given I have a completed call with saved transcript text "Friday confirmed."
    When I open the live transcript
    Then I should see "Call ended"
    And I should see "Friday confirmed."

  # User Story 3: Keep live transcripts private

  Scenario: A Pro user can open their own live transcript
    Given I have an in-progress call for live transcription
    When I open the live transcript
    Then I should see "Live transcript"
    And the live transcript feed should be available

  Scenario: A Free user sees an upgrade prompt
    Given my live transcription account is on the "free" plan
    And I have an in-progress call for live transcription
    When I open the live transcript
    Then I should see a live transcription upgrade link
    And the live transcript feed should be unavailable

  @allow-rescue
  Scenario: A user cannot read another user's live transcript
    Given another user owns an in-progress call for live transcription with private text "My appointment confirmation is Q7B9."
    When I open the live transcript
    Then the live transcript request should return 404
    And the live transcript feed should be unavailable
    And I should not see "My appointment confirmation is Q7B9."