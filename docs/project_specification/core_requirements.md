# 2.0 Core Requirements
## 2.1 Language / Framework
 - **Backend**: The application is built using Ruby on Rails 8.1+ in an API-centric architecture. Rails will provide the core application logic, authentication and authorization, database access, background processing, and secure JSON REST endpoints under /api/v1/ for the application's core workflows.
 - **Web Client**: The primary web interface will use React with Tailwind CSS to provide the user dashboard and application interface. The React client will communicate with the Rails backend through the REST API, allowing users to create and manage call requests, view call history and transcripts, manage their account, and interact with other application functionality.
 - **Real-Time Communication**: Action Cable / WebSockets will be used for real-time communication between the Rails backend and the web client. This will allow live call status updates and streaming call transcriptions to appear in the dashboard while an AI agent is actively making a call.
## 2.2 Role-Based Access Control (RBAC)
The application will use a three-tier hierarchical role-based authorization strategy enforced server-side using Pundit. The three roles reflect the different types of people who interact with the system: platform administrators, employees responsible for managing business information and quality control, and end users who delegate phone tasks to their AI agent.

| Role | Hirerachy Level | Capabilities & Access Permissions | Restrictions |
| ---- | --------------- | --------------------------------- | ------------ |
| Platform Administrator | Level 3 (Highest) | Has full system access. Can manage employee and user accounts, modify global application settings, review system-wide call logs and quality-control information, manage roles, and oversee billing and subscription configuration. | No application-level restrictions. |
| Employee | Level 2 | Can access quality-control tools and call logs, review completed calls and their transcripts, and create, edit, or remove business contact information such as company names, phone numbers, and categories. | Cannot create call requests on behalf of users, cannot modify users' personal information, cannot modify call history, and cannot change platform-level settings or user roles. |
| User | Level 1 | Can create and manage their own call requests, view available businesses and their contact information, view their own call history and transcripts, manage their subscription, and view and edit their own personal information. | Cannot view or modify other users' personal information or call histories, cannot edit completed call history, and cannot access employee or platform-administration tools. |

Authorization will be enforced on the Rails server rather than relying only on frontend restrictions. This ensures that users cannot bypass permissions by directly calling the /api/v1/ endpoints. Pundit policies will determine whether a user is authorized to perform an action on each resource.
## 2.3 Non-Trivial External API Integration
The application integrates with several external APIs and services. These integrations involve two-way communication and require the Rails application to process information received from external systems rather than simply displaying externally fetched data.
 - **Google Calendar API/Cal.com**: The application will integrate with Google Calendar or Cal.com to coordinate scheduled calls and appointments. When a user creates a call request, they can specify when the AI agent should initiate the call. Rails will create or update the corresponding calendar event through the external API. Conversely, changes made to the calendar can be received by the application through the external service's callbacks/webhooks and reflected in the application's call request. This creates a two-way synchronization between the application's scheduling system and the user's calendar.
 - **Twilio/Telnyx/Flowroute**: The application will integrate with a telecommunications provider to place and manage the actual phone calls made by the AI agent. Rails will send call instructions to the provider, including the destination phone number and call configuration, and the provider will return call status information and events such as whether the call connected, ended, failed, or reached voicemail. Webhooks will allow these events to be sent back to Rails, where they will update the corresponding Call and CallRequest records. The resulting call information can then be displayed to the user and used to trigger subsequent processing such as transcription and follow-ups. 
 - **Stripe**: Stripe will be used to manage user subscriptions and billing. The Rails application will communicate with Stripe when a user subscribes, upgrades, downgrades, or cancels a plan. Stripe webhooks will provide the reverse direction of communication: changes made through Stripe, such as subscription cancellation, payment-status changes, or updated billing information, will automatically be received by Rails and reflected in the user's subscription record. Stripe will also support discount codes and subscription pricing, allowing the application to apply promotional discounts while keeping Stripe as the source of truth for payment processing.
Together, these integrations allow the Rails application to coordinate scheduling, telephone communication, and billing while maintaining synchronized application state. The backend processes both outbound requests and inbound events from external services rather than treating the APIs as simple read-only data sources.

## 2.4 Persistent Data Storage & Migrations

The application will use PostgreSQL as its relational database. The schema will consist of the following tables:

| Table | Key Fields | Relationships |
|---|---|---|
| Users | id, first_name, last_name, email, date_created, last_login, role, phone, preferred_language, subscription_tier | Has many CallRequests, Subscriptions, and Integrations |
| CallRequests | id, user_id, task_description, business_id, status, priority, scheduled_time, date_created | Belongs to User and BusinessContact; has many Calls |
| Calls | id, call_request_id, business_contact_id, callee, start_time, end_time, duration, outcome_status, transcript, phone_number_dialed, recording_url | Belongs to CallRequest and BusinessContact |
| Transcripts | id, call_id, full_text, timestamped_segments, speaker_label, confidence_score, date_created | Belongs to Call |
| Subscriptions | id, user_id, plan_tier, stripe_customer_id, stripe_subscription_id, status, renewal_date, price | Belongs to User |
| BusinessContacts | id, business_id, business_name, phone_number, category, avg_hold_time, last_called_date | Has many CallRequests and Calls |
| Integrations | id, user_id, provider, token | Belongs to User |

Changes to the schema will be managed via Rails migrations. Whenver new tables,
columns indexes, foreigns keys, or other elements are added/modified, a new
Rails migration will be created and commited to the repo. This gives version 
control and history for the data bases changes. It also allows local copys to
remain in synch. 

## 2.5 Modern Authentication & Security 

The app will use Devise with devise_jwt for user authentication. Upon
successful login from the user, the backend (Rails) will issue a JWT.
The JWT is stored in a secure, HTTP-only cookie. This prevents access from
the client-side via javascript. The cookies will also use SameSite settings.
Traffic related to auth will be over HTTPS in prod. Upon logout, the JWT
will be revoked.

User passwords are never stored in plaintext. Devise uses bcrypt. This
hashes the passwords before putting them into the database. Auth is
handled through Pundit. This ensures only authenticated users can do actions
based on their own roles. Rails API will use rack-cors. This has an
allowlist of the permitted frontend origins. Requests only accepted from
them. Any requests that perfrom state changes will use CSRF protection. 
Any sensitive credentials or tokens will be encrpyed and not returned
through normal API responses. 

## 2.6 Documented RESTful API

| Endpoint | Endpoint Description |
|---|---|
| `POST /api/v1/users` | Creates a new user record using required fields (first_name, last_name, email, phone, preferred_language) and initializes default metadata (date_created, last_login, role, subscription_tier) |
| `GET /api/v1/users` | Retrieves a JSON list containing profile details for all registered system users. |
| `GET /api/v1/users/<ID>` | Returns the profile data for user <ID>, used to populate account settings and configure application localization settings. |
| `PATCH /api/v1/users/<ID>` | Partially updates attributes on user <ID> without requiring a full record payload. |
| `DELETE /api/v1/users/<ID>` | Permanently deletes a user account and purges all associated system records. |
| `POST /api/v1/call_requests` | Creates a new phone task for the AI agent to execute on behalf of the authenticated user. |
| `GET /api/v1/call_requests` | Returns all call requests created by and belonging to the authenticated user. |
| `GET /api/v1/call_requests/<ID>` | Fetches status and details for a specific call request by ID. |
| `PATCH /api/v1/call_requests/<ID>` | Modifies call request attributes, such as execution status or priority level. |
| `DELETE /api/v1/call_requests/<ID>` | Cancels an unexecuted task request or deletes an old task record. |
| `GET /api/v1/calls` | Fetches historical log of call execution attempts associated with the authenticated user. |
| `GET /api/v1/calls/<ID>` | Returns detailed telemetry for a single call attempt, including duration, associated request ID, and status. |
| `POST /api/v1/transcript` | Saves a completed call transcript including timestamped speaker segments, full text, and agent confidence metrics. |
| `GET /api/v1/transcript/<ID>` | Fetches transcript <ID> data including full text, timestamps, speaker tags (agent/human), and confidence scores. |
| `GET /api/v1/subscription` | Retrieves the active billing plan details for user <ID> |
| `POST /api/v1/subscription` | Registers a new subscription entry linked to Stripe customer and subscription IDs |
| `PATCH /api/v1/subscription` | Updates plan tiers (upgrade/downgrade) or updates payment routing settings via Stripe |
| `POST /api/v1/business_contacts` | Adds a new business contact (name, phone number, category) for the agent to contact |
| `GET /api/v1/business_contacts` | Lists saved business contacts alongside calculated hold times and last-called dates |
| `GET /api/v1/business_contacts/<ID>` | Returns contact details and call history metrics for business <ID> |
| `PATCH /api/v1/business_contacts/<ID>` | Updates user-editable contact details (name, phone number, industry) |
| `DELETE /api/v1/business_contacts/<ID>` | Removes a saved business contact from the user’s account |
| `POST /api/v1/integrations/` | Connects an authorized third-party integration (e.g., Google Calendar, Gmail) |
| `GET /api/v1/integrations/` | Returns all active third-party service connections for the authenticated user |
| `DELETE /api/v1/integrations/<ID>` | Disconnects and revokes access for integration <ID> |

The API will use HTTP status codes to indicate the result of requests:
- `200 OK` for successful requests
- `201 Created` for successful resource creation
- `401 Unauthorized` for unauthenticated requests
- `403 Forbidden` for unauthorized actions
- `404 Not Found` for missing resources
- `422 Unprocessable Entity` for invalid request data.

The API will be automatically documented using OpenAPI/Swagger. The
documentation will include the available endpoints, request and response 
formats, authentication requirements, and possible HTTP status codes.
We will use the `rswag` gem: request specs written in RSpec describe each
endpoint, `rake rswag:specs:swaggerize` generates `swagger/v1/swagger.yaml`
from those specs, and Swagger UI serves the docs at `/api-docs`. Because the
docs are generated from passing tests, they stay in sync with the real API.

## 2.7 Subscription Tiers & Feature Toggling

The application offers two service tiers. Payments run through Stripe in test mode.

| Capability | Free | Pro |
|---|---|---|
| Call requests per month | 5 | 100 |
| Call minutes per month | 30 | 600 |
| AI call delegation, call status, history & transcripts | Yes | Yes |
| Real-time call transcription | No | Yes |
| Automated follow-ups | No | Yes |
| Calendar-synced scheduling & email integrations | No | Yes |
| Call priority in the queue | Standard | High |

**Enforcement mechanism:**
- **Source of truth:** each user's tier is stored in `users.subscription_tier` and in the `Subscriptions` table. It is only changed by the Stripe webhook handler (`customer.subscription.created/updated/deleted`) after Stripe confirms the change, so clients cannot upgrade themselves by editing their own record.
- **Tier configuration:** a `Plan` config (`config/plans.yml`) defines each tier's limits and its enabled features (for example `pro: { monthly_calls: 100, features: [live_transcription, follow_ups, calendar_sync] }`). Administrators can adjust limits from the admin panel.
- **Feature toggling:** a `Subscriptions::FeatureGate` service exposes `user.feature_enabled?(:live_transcription)`. Pundit policies call it (for example `IntegrationPolicy#create?` requires `calendar_sync`), and API controllers use a `require_feature!(:follow_ups)` before-action. If the user's tier doesn't include the feature, the API returns `403 Forbidden` with an `upgrade_required` error code, which the React client shows as an upgrade prompt.
- **Usage limits:** before a `CallRequest` is created, `Subscriptions::UsageLimiter` counts the user's `UsageRecords` for the current billing period (see 2.8). If the limit has been reached, the API returns `429 Too Many Requests` and the request is not queued.
- **Downgrades:** when Stripe reports a downgrade or cancellation, Pro-only features are disabled at the next request, and scheduled Pro-only follow-ups are cancelled by a background job.

## 2.8 Usage Tracking & Auditing

The system keeps two append-only records: **usage records** for tier limits and billing, and **audit logs** for security accountability.

| Table | Key Fields | Purpose |
|---|---|---|
| UsageRecords | id, user_id, call_id, metric (`call_request`, `call_minutes`), quantity, billing_period_start, created_at | Counts calls and minutes per billing period, used by the usage limiter (2.7) and the user's usage dashboard. |
| AuditLogs | id, actor_id, actor_role, action, auditable_type, auditable_id, changes (jsonb), ip_address, user_agent, created_at | Records who did what, to which resource, and when. |

**Usage tracking:** when a call request is created, a `call_request` usage record is written. When the telephony provider's webhook reports a completed call, a background job writes a `call_minutes` record using the call's duration. The user dashboard and the limit checks sum these records for the current billing period.

**Audited events:**
- Authentication: login, logout, failed login attempts, and password changes.
- Authorization: role changes and account suspensions or deletions made by administrators.
- Data changes: creating, updating, or deleting call requests, business contacts, and integrations, including the before and after values.
- Billing: subscription upgrades, downgrades, and cancellations received from Stripe webhooks.
- Staff actions: an employee viewing another user's call transcript during quality review.

**Implementation:** a model concern (`Auditable`) adds `after_create/update/destroy` callbacks that write an `AuditLog` row, with the current user and request IP taken from `Current` attributes. Authentication and webhook events are logged explicitly in their controllers. Audit rows are never updated or deleted through the application. Only Platform Administrators can read them, via `GET /api/v1/audit_logs` (filterable by actor, action, resource, and date range) and the Audit Log Viewer.