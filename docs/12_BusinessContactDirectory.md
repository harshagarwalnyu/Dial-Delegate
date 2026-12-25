# Feature 12: Business Contact Directory Management

**Target user:** Employee and Platform Administrator (staff-only, all tiers)
**Spec reference:** `docs/project_specification/feature_list.md` (Business Contact Directory Management), `core_requirements.md` sections 2.2 (RBAC), 2.4 (BusinessContacts table) and 2.8 (audited data changes)

Staff keep the shared directory of businesses that the AI agent calls. Every user's Service Finder (feature 1) searches this directory, so a wrong phone number here sends everyone's calls to the wrong place. Staff can add, edit, and remove business records (name, phone number, category, location). Regular users can only read the directory through the Service Finder; they cannot change it.

Phone numbers are stored in E.164 format (`+18007526633`) and shown in US format (`(800) 752-6633`), so the same number typed as `800.752.6633` or `(800) 752-6633` is recognised as a duplicate.

## User Story 1: Add a business to the directory

As an employee
I want to add a new business with its phone number, category, and location
So that users can find it in the Service Finder and the agent can call it

**Acceptance criteria**
- **Happy path:** Given I am an employee or an admin on the new business page, when I enter "Con Edison", "(800) 752-6633", "Utilities" and "New York, NY" and press "Create Business", then I see "Business contact was successfully created.", the directory lists Con Edison with "(800) 752-6633", and the phone number is saved as `+18007526633`.
- **Sad path:** Given I leave the business name or category blank, or enter a phone number that is not a valid US number (e.g. "12345"), when I press "Create Business", then I see the matching error ("Business name can't be blank", "Category can't be blank", "Phone number is not a valid US phone number") and nothing is saved.
- **Sad path:** Given I am a regular user, when I try to open the business directory, then I see "You are not authorized to view that page" and I am sent to the home page.
- **Edge path:** Given "Con Edison" is already saved with `+18007526633`, when I add "ConEd" with the same number written as "800.752.6633", then I see "Phone number is already used by Con Edison" and no duplicate record is created.

## User Story 2: Correct a business's details

As an employee
I want to edit a business's name, phone number, category, or location
So that the agent always calls the right, up-to-date number

**Acceptance criteria**
- **Happy path:** Given "Comcast" is in the directory, when I change its phone number to "(800) 934-6489" and press "Update Business", then I see "Business contact was successfully updated." and the directory shows the new number.
- **Happy path (audit):** Given I change Comcast's phone number, then an audit log entry records me (and my role) as the actor, the action `update`, and the phone number's old and new values, as spec 2.8 requires.
- **Sad path:** Given I clear the business name, when I press "Update Business", then I see "Business name can't be blank" and the saved record keeps its name.
- **Edge path:** Given Comcast has call statistics (an average hold time of 9 minutes and a last-called date), when I edit it, then those fields are not on the form and they are unchanged after saving, because they are calculated from real calls.

## User Story 3: Remove a business from the directory

As an employee
I want to remove a business that has closed or was added by mistake
So that the Service Finder stops offering it to users

**Acceptance criteria**
- **Happy path:** Given a business has never been called, when I press "Delete" next to it, then I see "Business contact was successfully deleted." and the record is removed.
- **Edge path:** Given a business already has call history, when I press "Delete" next to it, then it is archived instead of deleted ("Comcast has call history, so it was archived instead of deleted."), it leaves the directory and the Service Finder results, and past calls still show which business they went to.
- **Sad path:** Given I am a regular user, when I send a delete request for a business directly (bypassing the UI), then the request is refused and the business still exists.

**Out of scope:** Importing businesses in bulk from a file or an external API, letting users suggest new businesses, business hours and phone menu (IVR) notes, and restoring archived businesses from the UI (an admin can do it from the console).

## MVC Components

- **Models:**
  - `BusinessContact` (existing table): `business_name:string`, `phone_number:string`, `category:string`, `avg_hold_time:integer` (seconds), `last_called_at:datetime`, plus `location:string` (also used by the Service Finder, feature 1) and a new `archived_at:datetime`. Validates presence of `business_name` and `category`, normalizes `phone_number` to E.164 before validation (`normalizes :phone_number`), validates it as a US number, and validates its uniqueness among non-archived businesses with the message "is already used by <name>". `has_many :calls` and `has_many :call_requests` (via `business_id`), `scope :active, -> { where(archived_at: nil) }`, and `#formatted_phone_number` for display. Includes the `Auditable` concern.
  - `AuditLog` (spec 2.8): `actor_id`, `actor_role`, `action`, `auditable_type`, `auditable_id`, `audited_changes:json`, `ip_address`, `user_agent`, `created_at`. The spec describes a jsonb column named `changes`. SQLite (our database) has no jsonb type, so it is a `json` column, and `changes` clashes with `ActiveRecord::Base#changes`, so it is named `audited_changes`. The `Auditable` concern writes a row `after_create/update/destroy` using `Current.user`.
- **Policy:** `BusinessContactPolicy` (Pundit): `index?`, `new?`, `create?`, `edit?`, `update?` and `destroy?` are allowed for `employee` and `admin` roles only. `ApplicationController` rescues `Pundit::NotAuthorizedError` by redirecting home with "You are not authorized to view that page". Users read businesses only through the Service Finder, which uses `BusinessContact.active`.
- **Views:**
  - `business_contacts/index.html.erb`: the directory table (`data-business-directory`), one row per active business with name, formatted phone number, category, location, average hold time, last called date, an "Edit" link and a "Delete" button, plus an "Add Business" link.
  - `business_contacts/_form.html.erb` (used by `new` and `edit`): "Business name", "Phone number", "Category" and "Location" fields with inline validation errors, and "Create Business" / "Update Business" buttons. The call statistics are shown read-only, not as fields.
- **Controllers:**
  - `BusinessContactsController` (existing, currently empty) with `index`, `new`, `create`, `edit`, `update` and `destroy`. Every action calls `authorize`. `destroy` deletes the record when it has no calls or call requests, and otherwise sets `archived_at` and shows the archived message.
  - `Api::V1::BusinessContactsController` exposes the same actions under `/api/v1/business_contacts` for the React client, with the same Pundit policy (403 for regular users) and 422 with error messages for invalid data.

## Implementation notes

- The staff directory is served by `Staff::BusinessContactsController` under `/staff/business_contacts` (index, new, create, edit, update, destroy), because feature 0 already lets regular users read `/business_contacts` and `/business_contacts/:id`. Authorization uses `Staff::BusinessContactPolicy`, and `ApplicationController` turns `Pundit::NotAuthorizedError` into "You are not authorized to view that page".
- Phone numbers are normalized and formatted by `UsPhoneNumber`. Ten digits, or eleven starting with 1, are accepted, in any punctuation.
- `BusinessContact#remove!` deletes a business, or archives it when calls or call requests point at it. Archived businesses are hidden from the staff directory, the call request form and the provider list.
- `Auditable` writes an `AuditLog` row after every create, update and destroy, using `Current.user`, `Current.ip_address` and `Current.user_agent` set by `ApplicationController`.
- The archive scenario checks the call request form, the place users currently pick a business. Once the Service Finder (feature 1) is built, it should search `BusinessContact.active` so archived businesses stay hidden there too.
- Not built in this increment: `Api::V1::BusinessContactsController`.
