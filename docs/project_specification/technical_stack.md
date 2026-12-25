# 3.0 Technical Stack

| Component            | Technology | Rationale |
|----------------------|------------|-----------|
| Language             | Ruby 4.0.7 | Offers high developer productivity, clean syntax, and strong ecosystem support for web service development. |
| Web Framework        | Rails 8.1 | Provides out-of-the-box support for RESTful API conventions, database migrations, security best practices, and background processing. Serves a versioned REST API under `/api/v1`. |
| Frontend             | React + Tailwind CSS | Single-page web client for creating call requests, following calls live, and reviewing history and transcripts. Consumes the `/api/v1` endpoints, so a future mobile client can reuse the same API. |
| Real-Time Updates    | Action Cable (WebSockets) | Streams live transcripts and call status from Rails to the React client as a call happens. |
| Database             | PostgreSQL | Our data is highly relational (users → call requests → calls → transcripts), so a relational database with foreign keys and ACID transactions keeps call and billing records consistent. Schema is version-controlled through Rails migrations, and PostgreSQL is Heroku's managed database (Heroku Postgres). |
| File Storage         | Active Storage | Stores call audio recordings and attaches them to their call records. |
| Cache & Queue Store  | Redis / Solid Cache, Sidekiq / Solid Queue | Caching layer and pub/sub broker for real-time WebSocket communication; runs asynchronous background jobs such as call post-processing, automated SMS follow-ups, and webhook delivery. |
| Authentication       | Devise + JWT (HTTP-only cookies), bcrypt, Google OAuth 2.0 | Devise handles registration and login with bcrypt-hashed passwords; JWTs in secure HTTP-only cookies authenticate the React client against the API; Google OAuth 2.0 connects users' calendar and email integrations. |
| Authorization        | Pundit | Policies enforce hierarchical role-based access control across Platform Administrators, Support Staff, and Standard Users. |
| Testing Framework    | RSpec-Rails + FactoryBot | Automated testing suite for backend routes, models, and background jobs. RSpec's readable `describe`/`it` syntax fits the course's Behavior-Driven Development workflow, and FactoryBot builds realistic test records without brittle fixtures. |
| API Documentation    | OpenAPI / Swagger | `/api/v1` endpoints are documented automatically, giving the React client (and a future mobile client) an always-current API reference. |
| External APIs        | Twilio / Telnyx / Flowroute, LLM voice pipeline (STT → LLM → TTS), Google Calendar API / Cal.com API, Stripe API (test mode) | The telephony provider places calls and streams audio both ways; the voice pipeline conducts the live conversation; the calendar APIs read availability and book appointments during a call; Stripe handles Free/Pro subscription billing and webhooks. |
| Deployment / Hosting | Heroku | Deploys straight from Git, detects Rails automatically, and provides managed add-ons (Heroku Postgres) and config vars for API keys, so the team doesn't have to manage servers. |
