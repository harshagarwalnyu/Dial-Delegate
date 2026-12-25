# 1.0 Project Overview

Our application is a SaaS platform that gives every user a **personal AI calling agent**: an assistant that phones customer service lines on the user's behalf. The user describes a task in plain language ("reschedule my dentist appointment to next week", "cancel my gym membership"), and the agent gathers the needed context from the user's connected accounts, places the call, holds the conversation with the representative, and reports back with the outcome and a full transcript.

### Purpose

Every week people lose time to short, scripted phone calls: confirming an appointment, returning a broken item, cancelling a subscription, booking a table. These calls follow a predictable pattern (name, date, reason, account number), yet they still mean sitting on hold, navigating phone menus, and digging through email for order numbers and receipts. Businesses have already automated their side of these conversations with IVRs and AI agents; the caller's side is still entirely manual. Our system closes that gap. It does not try to replace human conversation in general. It takes over one narrow, repetitive category of task that has already become robotic on the business side, and gives people their time back.

### Target Users

- **Busy consumers** who frequently deal with customer service and cannot afford long hold times: students, working parents, and people with long or irregular work hours.
- **Users with accessibility needs**, for whom phone calls are a real barrier rather than an inconvenience: people with hearing or speech impairments, phone anxiety, or health conditions that make calls difficult.
- **Non-native speakers**, who can instruct the agent in their preferred language while the agent speaks with the business in the business's language.

These users interact with the system through three hierarchical roles:

1. **Platform Administrators:** full system access. They manage platform configuration, subscription tiers, the shared business contact directory, user accounts, and the audit log.
2. **Support Staff:** handle user issues without access to system settings. They review failed or disputed calls, correct business contact records, and resolve basic billing questions.
3. **Standard Users:** create call requests, follow calls live, review their call history and transcripts, connect integrations, and manage their own subscription (Free or Pro).

### System Scope

**In scope**

- Account registration, login, and profile management, including preferred language.
- Creating, prioritizing, scheduling, and cancelling **call requests**: tasks delegated to the agent in plain language.
- Placing outbound calls to **business contacts** and recording each **call** attempt with its outcome (success, voicemail, no answer, failed), duration, and audio recording.
- **Live and stored transcripts**, so users can follow a call in real time and review past calls.
- **Integrations** with the user's calendar and email, so the agent can pull context such as dates and order numbers, and book appointments directly into the user's schedule.
- **Subscription tiers** (Free and Pro) that limit monthly calls and unlock premium features such as calendar booking and automatic follow-ups.
- **Recaps and follow-ups**, so multi-step issues are tracked until they are resolved.

**Out of scope**

- Inbound calls (the agent answering calls on the user's behalf).
- Business-facing products such as call-center tooling; the system serves the caller, not the company.
- Autonomous legal, medical, or financial decisions; the agent only carries out well-defined tasks the user has described.

### Technical Context

The system is a **multi-feature, multi-tenant SaaS web application** built with **Ruby on Rails 8.1** (Ruby 4.0.7). The backend is a versioned REST API under `/api/v1` (users, call requests, calls, transcripts, subscriptions, business contacts, integrations), documented automatically with OpenAPI/Swagger and consumed by a React + Tailwind web client. A mobile client is a stretch goal that would use the same API endpoints. Action Cable (WebSockets) streams live transcripts and call status to the browser.

**Hierarchical role-based access control** is enforced with Pundit policies. **Authentication** uses Devise with JWTs delivered in secure HTTP-only cookies and bcrypt-hashed passwords; Google OAuth 2.0 connects calendar and email integrations. **Persistent storage** is PostgreSQL with a formal schema version-controlled through Rails migrations, plus Active Storage for call recordings. Every call minute and key user action is written to a **usage and audit log**, which drives tier usage limits and gives administrators an accountability trail.

The system's core functionality depends on **non-trivial, two-way external API integrations**: a telephony provider (Twilio, Telnyx, or Flowroute) to place calls and stream audio in both directions; an LLM-driven voice pipeline (speech-to-text, language model, text-to-speech) that conducts the live conversation; the Google Calendar / Cal.com APIs to read availability and write bookings during a call; and **Stripe** (in test mode) for Free/Pro subscription billing and its webhooks.
