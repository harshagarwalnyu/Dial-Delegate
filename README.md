# Dial Delegate

[![CI](https://github.com/harshagarwalnyu/Dial-Delegate/actions/workflows/ci.yml/badge.svg)](https://github.com/harshagarwalnyu/Dial-Delegate/actions/workflows/ci.yml)

**[Click through the demo](https://harshagarwalnyu.github.io/Dial-Delegate/)**: pages saved from the real app, with a replay of a live call.

Hand your customer service calls to an agent. You describe the problem and approve the details. The agent makes the call, tries again if nobody answers, streams the transcript while it talks, and tells you the result.

Built with Ruby on Rails 8.1 as a five-person team project for CS-UY 4513 Software Engineering at NYU Tandon.

![The live transcript of a simulated call](docs/images/live-transcript.jpg)

> **The phone calls are simulated.** No phone provider and no language model is connected, so the app never dials a real number. Everything around the call is real: queueing, retries, live streaming, billing by the minute, and staff review. [`CallProviders::Simulated`](app/services/call_providers/simulated.rb) is the one class to replace to place real calls.

## Try it

You need the Ruby version in [`.ruby-version`](.ruby-version).

```bash
bin/setup --skip-server
bin/rails db:seed
bin/dev
```

Open http://localhost:3000. Every demo account uses the password `demo-password`.

| Account | What it shows |
|---|---|
| `pat@example.com` | Pro user with finished, waiting and new call requests |
| `fay@example.com` | Free user, with smaller limits and no live transcript |
| `eli@example.com` | Employee: call review queue and business directory |
| `ada@example.com` | Admin: everything above, plus user roles and suspensions |

Sign in as Pat, open "Cancel my Streamly Premium plan", fill in the details, press **Confirm**, then **Watch live**.

The last four digits of the business phone number choose how a simulated call ends:

| Digits | Result |
|---|---|
| `0101` | Nobody answers, so a follow-up is set for one hour later |
| `0102` | Voicemail, so a follow-up is set |
| `0103` | The call fails |
| anything else | Somebody answers and the request completes |

In production a recurring job places follow-ups when they are due. In development, run it by hand: `bin/rails runner "PlaceDueFollowUpsJob.perform_now"`.

## How a call works

```mermaid
flowchart LR
  A[User confirms the request] --> B[StartCallJob]
  B --> C[CallAgent]
  C <--> D[Call provider<br/>simulated]
  C -- each line --> E[Action Cable] --> F[Live transcript page]
  C --> G{Result}
  G -- answered --> H[Completed<br/>minutes recorded]
  G -- no answer or voicemail --> I[Follow-up in 1 hour<br/>Pro only, 3 attempts at most]
  I --> C
  G -- failed --> J[Failed]
```

Some details that took care to get right:

- **One call per request.** The agent claims the request under a row lock, so a double click or a repeated job cannot call twice. Follow-ups are claimed the same way.
- **Limits hold under load.** The monthly limit check and the save share one lock on the user, so two requests sent together cannot both pass.
- **Cancel works during a call.** The agent checks for it between lines and does not overwrite the cancelled status.
- **Stripe decides who is Pro.** Only a signed webhook changes the plan. Returning from the checkout page does not.
- **Late pages catch up.** The transcript page asks for the lines it missed, then puts new lines in order.

## Features and who built them

Each feature has a written spec in [`docs/`](docs/team_feature_index.md) and Cucumber scenarios in [`features/`](features).

| Team member | Features |
|---|---|
| Riccardo Bean | Call requests, service finder, accounts |
| William Abraham | Call status, call history, automated follow-ups |
| Kamal Nawbar | Live transcripts, user updates, calendar scheduling |
| Harsh Agarwal | Google integrations, call quality review, user and role management |
| Skyler Damaghi | Subscriptions and billing, usage dashboard, business directory |

After the course version, Harsh Agarwal added the call agent and its simulated provider, the interface and navigation, demo data, security scans in CI, and fixes for two request races.

## Tests

```bash
bundle exec rspec
bundle exec cucumber
bin/rubocop && bin/brakeman && bin/bundler-audit
```

Last full run (2026-12-25): 638 RSpec examples and 195 Cucumber scenarios, all passing. Together they cover 98.9% of the lines. Brakeman and bundler-audit reported no problems. The live transcript scenarios use a real browser, so Chrome must be installed.

## Settings

All of these are optional. Without them, the matching feature is off or shows an error message.

| Variable | Used for |
|---|---|
| `STRIPE_SECRET_KEY`, `STRIPE_PRO_PRICE_ID`, `STRIPE_WEBHOOK_SECRET` | Upgrading to Pro (use Stripe test mode) |
| `GOOGLE_CLIENT_ID`, `GOOGLE_CLIENT_SECRET` | Connecting Google Calendar and Gmail |
| `CALL_LINE_DELAY` | Seconds between lines in a simulated call (1.5 by default) |

## Known limits

- Calls are simulated, as described above.
- Booking a call into a calendar has the page, the rules and the tests, but no Google Calendar adapter yet. The Google connection is read-only.
- Times are shown in New York time for every user.
- The documents in [`docs/project_specification`](docs/project_specification/README.md) are the original plan. They mention React, JWT, PostgreSQL and a public API. The app that was built uses server-rendered Rails pages, session cookies and SQLite.

## Reuse

The five authors share the copyright. There is no open-source licence, so please ask before you reuse the code.
