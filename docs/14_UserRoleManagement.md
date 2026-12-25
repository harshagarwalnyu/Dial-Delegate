# Feature 14: User & Role Management

**Owner:** Harsh Agarwal
**Target user:** Platform Administrator (admin-only)
**Spec reference:** `docs/project_specification/feature_list.md`, row 14

Administrators view and search user accounts, assign roles (User, Employee, Platform Administrator), and suspend, reactivate or delete accounts.

## User Story 1: View and search user accounts

As a platform administrator
I want to see every account and search by name or email
So that I can quickly find the person I need to help or act on

**Acceptance criteria**
- **Happy path:** Given several accounts exist, when I open the user management page, then I see each account's name, email, role and status.
- **Happy path:** Given several accounts exist, when I search for part of a name or email, then only matching accounts are listed.
- **Sad path:** Given I am signed in as an employee, when I try to open the user management page, then I see "You are not authorized to view that page" and I am sent to the home page.
- **Edge path:** Given no account matches my search, when I search, then I see "No users match" and an empty list rather than an error.

## User Story 2: Assign roles

As a platform administrator
I want to change an account's role
So that staff get the tools they need and nobody keeps access they shouldn't have

**Acceptance criteria**
- **Happy path:** Given a regular user account, when I choose "Employee" as the role and press "Update Role", then I see "Role updated" and the account is listed as an Employee.
- **Sad path:** Given a user account, when a role that does not exist is submitted for it, then the change is rejected with "Role is not included in the list" and the role stays the same.
- **Edge path:** Given I am the only administrator, when I try to change my own role to "User", then I see "You cannot remove the last administrator" and I stay an administrator.

## User Story 3: Suspend, reactivate and delete accounts

As a platform administrator
I want to suspend, reactivate or delete an account
So that I can stop abuse quickly and still undo a suspension made by mistake

**Acceptance criteria**
- **Happy path:** Given an active account, when I press "Suspend", then I see "Account suspended", the account shows "Suspended", and that person sees "Your account is suspended" and stays signed out if they try to sign in.
- **Happy path:** Given a suspended account, when I press "Reactivate", then I see "Account reactivated" and the account shows "Active".
- **Sad path:** Given an account, when I press "Delete Account" after typing an email that doesn't match it into the confirmation box, then I see "Confirmation does not match" and the account is not deleted.
- **Happy path:** Given an account, when I type its exact email into the confirmation box and press "Delete Account", then I see "Account deleted" and the account is gone from the list.
- **Edge path:** Given I am signed in as an administrator, when I open my own account's page, then no "Suspend" or "Delete Account" button is shown, so I can't lock myself out.

**Out of scope:** Bulk actions on many accounts at once, and the audit log of these actions (feature 16, Audit Log Viewer, records them).

## MVC Components

- **Model:** `User` (existing). Add `status:string` (default `"active"`, values `active` / `suspended`). Add `ROLES = %w[user employee admin]` with `validates :role, inclusion: { in: ROLES }`, a `search(query)` scope matching first name, last name or email with a parameterized `LIKE`, and a `before_update` / `before_destroy` guard that blocks removing or deleting the last `admin`. Sign-in (feature 8) refuses accounts whose status is `suspended`.
- **Views:** `admin/users/index.html.erb` (search form plus a table with id `users-table` and one row per account), `admin/users/show.html.erb` (role select with "Update Role", "Suspend" / "Reactivate" buttons, and a delete form that asks for the account's email to confirm).
- **Controllers:** `Admin::UsersController` with `index` (with `?q=` search), `show`, `update` (role changes), `suspend`, `reactivate` (member `patch` routes) and `destroy`. A `require_admin` before-action redirects anyone who isn't an `admin` to the home page.
