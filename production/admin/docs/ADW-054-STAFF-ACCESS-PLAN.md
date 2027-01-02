# ADW-054 / ADW-055 — Staff logins and access control plan

Written 2027-01-02 from a source read of the `admin` branch at `590dfd89`. See **Status** for what is built.
Tasks: [ADW-054, ADW-055 and part of ADW-056](../TASKS.md).

## Goal

1. An authorized person creates a staff member in Admin with a username and password, and that person can sign in.
2. Access is set by roles. New roles can be made by ticking permissions, and the server enforces them.

## Owner decisions (2027-01-02)

| Topic | Decision |
| --- | --- |
| User ID | Short username, such as `ahmed.ops` |
| First password | Typed by the person creating the account. It stays valid; no forced change |
| Own password | Staff may change it themselves. Optional |
| Google sign-in | Stays next to the username form |
| Access control | Custom roles with permission ticks. A person may hold several roles |
| Who manages staff | The owner, plus anyone given the **Manage staff** permission (called "staff manager" below) |
| Staff manager and roles | May create and edit roles, but only tick permissions they hold |
| Approving, bank and Treasury roles | Only the owner creates these staff, resets their passwords or edits these roles |
| Lost authenticator | Not in this work. Handled by hand in the Firebase console |
| Staff manager limits | A staff manager may **not** also hold approving, bank, Treasury or Shipment permissions |

The owner scope of 2027-01-01 (direct Staff User creation in Admin) replaces the earlier decision to create staff only from the command line ([owner decisions, item 34](../../../docs/production/OWNER_DECISIONS_20261216.md)).

Keeping Manage staff apart closes a gap the owner-only rule leaves open: someone with both Treasury and Manage staff could create a second login that *records* an entry, then approve it from their own. The cost is that a staff manager can only hand out **Review applications**, **Review listings** and **Manage staff**; the owner creates everyone else.

## Status

- **Phase 1:** built and tested locally on 2027-01-02. Not deployed. The live Firebase check in step 1 is still open.
- **Phase 2:** built and tested locally on 2027-01-02. Not deployed. Sign-in was tried against the Firebase emulator, not a real project. The **Manage staff** tick moves to phase 3, so that no tick does nothing.
- **Phase 3:** not started.

## What existed before phase 1

- **Sign-in:** Google only, through Firebase. The server finds staff by their Firebase ID and checks status and permissions on every request (`backend/src/auth.ts`).
- **Staff directory:** the owner can rename, suspend, and grant or revoke Reviewer, Operations and Finance (`StaffDirectoryPage.tsx`, `admin-iam.ts`, migration 074). Every change needs a reason and is audited.
- **Creating staff:** command line only (`database/staff-admin.sh`).
- **Roles:** the tables support any role, but there is no way to create or edit one.

Four things stand in the way:

1. **The API server cannot create Firebase logins.** The only Firebase service account belongs to the push worker.
2. **Approval steps name a role.** `common_can_review` (migration 017) requires that exact role, so a custom role could never approve.
3. **Operations has no permission at all.** The database checks the role name `operations`. Several Finance checks also use the role name.
4. **About 40 migrations contain owner-only commands.** Settings, masters, shareholders, audit log and similar stay owner-only, so they are not offered as ticks. A tick that does nothing would mislead.

## Design

**Keep Firebase for passwords.** It already handles sessions, attempt limits and the authenticator app. `users.password_hash` stays unused, and passwords are never stored or logged by Shehnat.

**Username.** Firebase needs an email, so `ahmed.ops` becomes the hidden address `ahmed.ops@staff.shehnat.invalid`. `.invalid` is a reserved ending that can never receive mail. The login page adds it; no screen shows it.

**Permissions that can be ticked:**

| Permission | Code | Kind |
| --- | --- | --- |
| Review applications | `application.review` | General |
| Approve applications | `application.approve` | Owner-handled |
| Review listings | `listing.review` | General |
| Approve listings | `listing.approve` | Owner-handled |
| Verify bank accounts | `bank.verify` | Owner-handled |
| Treasury | `treasury.manage` | Owner-handled |
| Shipment operations | `shipment.operate` (new) | Owner-handled |
| Manage staff | `staff.manage` (exists, unused) | General |

Shipment operations is owner-handled because one operations person completes a Step and a different one verifies it.

An approve tick needs its matching review tick. The listing ticks also need **Review applications**, because the review queue uses it.

**Built-in roles** (Owner, Reviewer, Operations, Finance) are locked and keep exactly today's access. To vary one, create a new role. Nobody can create an owner from Admin.

## Phase 1 — Create staff with username and password (owner)

Uses the three existing roles, so it is useful on its own.

### 1. Prove Firebase first

On a test login in `shehnat-staging`: create through the API with the hidden address, sign in, reset the password, confirm the old session stops refreshing, delete. If `.invalid` is refused, choose another address on a domain Shehnat owns.

Needs from the owner: **Email/Password** enabled in Firebase, and a new service account allowed only to create, update and delete logins. This key could also change Investor logins, so it is never shared with the push worker. It reaches the API as one environment value, `STAFF_LOGIN_SERVICE_ACCOUNT`, because the staging preflight refuses extra file mounts. Without it the API still runs, and creating staff or resetting a password answers `staff_login_unavailable`.

The local Firebase emulator accepted the address and every step except one: it never ends old sessions after a reset, so that part can only be proven on `shehnat-staging`. The authenticator step of **Change my password** is also unproven, because the try-out ran without an authenticator.

Verify: the five steps above work.

### 2. Database — `243_staff_password_login.sql`

- `users.staff_username`: unique, staff only, 3 to 30 characters, `^[a-z][a-z0-9]*([._-][a-z0-9]+)*$`, cannot change.
- `staff_create(actor, issuer, subject, username, name, role, reason)`: owner only, one starting role, audited.
- `staff_password_target(actor, staff, version, reason)`: checks the right to reset, audits it, and returns the Firebase ID. Refuses owners, yourself and Google accounts.
- Return the username from the directory, own-identity and reviewer-picker reads.
- Add a smoke test for success and for each refusal.

Verify: `bash database/validate.sh` on a fresh disposable PostgreSQL 17.

### 3. Backend

- New `firebase-accounts.ts`: create, set password, delete. It shares the Google token code now inside `fcm.ts`. No new package.
- `POST /api/v1/staff/directory` and `POST /api/v1/staff/directory/:id/password`, in `admin-iam.ts`, with a tighter rate limit.
- Create order: database insert, Firebase create, commit. If Firebase fails, roll back. If the commit fails, delete the Firebase login. A login with no staff row has no access.
- Reset order: save the audit record, then change the password in Firebase. If Firebase fails, the record shows a reset that was asked for and the old password still works.
- Password 12 to 128 characters. Errors: `username_taken`, `weak_password`, `staff_login_unavailable`.
- Tests: success, each refusal, Firebase down, failed commit, and that the password never appears in logs, errors or audit.

Verify: `npm test` in `production/backend`.

### 4. Admin app

- **Login page:** username and password above "Sign in with Google". One message for any wrong username or password. The existing authenticator steps also handle password sign-in.
- **Create staff** at `/create-staff`: name, username, password, role, reason.
- **Reset password** in the staff directory, for username accounts.
- **Change my password** in the sidebar, for username accounts: current and new password. Firebase handles it directly, so it is not in the Shehnat audit log.

Verify: `npm test`, `npm run typecheck`, `npm run gen:api:check`, then in a browser: create a staff member, sign in as them, change the password, reset it, suspend them.

## Phase 2 — Custom roles (owner)

### 1. Database — `245_staff_custom_roles.sql`

- Add `shipment.operate` and give it to Operations and Owner.
- Let custom roles pass the checks that name a role. Built-in roles keep their exact current path:

| Function | Change for custom roles |
| --- | --- |
| `common_can_review` | Accept the step's permission; for listings accept `listing.approve` |
| `treasury_staff`, `withdrawal_decide`, `staff_record_shareholder_review`, `staff_shareholder_review` | Accept `treasury.manage` as finance |
| `shipment_actor`, `amendment_assignee_valid`, `overrun_staff_capabilities` | Accept `shipment.operate` as operations |
| `amendment_reviewer` | Accept the assigned reviewer with `listing.approve` |

- `staff_role_list`, and `staff_role_save` to create, rename, change ticks or deactivate. Add `roles.version` so a stale edit is refused.
- Refuse a change that leaves a holder with a pending review they can no longer decide, and refuse deactivating a role still in use.
- Let grant and revoke accept custom roles.
- Every save needs a reason and audits the ticks before and after.

Copy each function from its **latest** migration. `withdrawal_decide` is in 221 and `staff_shareholder_review` in 063; an older copy would silently undo later fixes.

Verify: `validate.sh`, including its race tests. A new smoke test gives a custom role each permission in turn and proves it can do that work and nothing else.

### 2. Backend

- `GET` and `POST /api/v1/staff/roles`, `PATCH /api/v1/staff/roles/:id`.
- Extend both permission-matrix tests with custom roles. The built-in role results must not change.

Verify: `npm test`, including the restricted-database tests.

### 3. Admin app

- **Roles** page under Users & Access: list, number of holders, tick form. Built-in roles are read-only.
- Create staff and the directory read their role choices from the server.
- Remove the "Editing role permissions" gap note in `adminNavigation.ts`.

Verify: in a browser, a "Junior Reviewer" role sees only its own screens, and removing a tick takes effect on the next request.

## Phase 3 — Staff managers

Migration `246_staff_managers.sql`. The database enforces these rules; the screens only reflect them.

1. Manage only staff whose access is no wider than your own.
2. Grant, create or edit only roles whose ticks you hold, both before and after the edit.
3. Never act on an owner, on yourself, or on a role you hold.
4. Manage staff cannot be combined with an owner-handled permission, across all of a person's roles.
5. Owner-handled roles and the people holding them are managed by the owner only.

The directory and roles lists return `canManage` for each row, so the app does not guess. The audit log stays owner-only.

Verify: smoke and API tests for every rule, including two simultaneous role changes that would together break rule 4.

## Documents to update

Done for phase 1: [ADR 0028](../../../docs/adr/0028-staff-username-logins.md), the IAM specification, the task list, the Admin README and the staging README and example settings. Done for phase 2: the same documents for custom roles, and `GLOSSARY.md`. Still to do with phase 3:

- ADR 0028: the staff manager limits.
- `docs/production/specifications/iam/`: owner-only provisioning and role management.

## Risks to know

- **Shared passwords.** Whoever types a password knows it until the staff member changes it. Until then the audit log cannot fully prove who acted. Ask approving and Treasury staff to change theirs.
- **Usernames can be occupied.** Anyone can register the hidden address directly with Firebase, which blocks that username. It gives no access to Shehnat.
- **Password length for self-changes** is checked by the app only. Firebase applies its own, weaker rule unless its password policy is raised to 12 characters.
- **No authenticator on staging.** It is off there until the pre-launch freeze, so a password alone is enough to sign in. Production refuses to start without it.
- **Lost phone.** In production that person is locked out until someone resets them in the Firebase console.
- **Password reset is not instant.** An open session can last up to 15 minutes. Suspending the person stops access at once.

## Not included

Resetting an authenticator, password-reset emails, moving Google staff to usernames, menu-by-menu View/Create/Edit ticks, the Investor and Broker parts of the users directory (ADW-053), new access for owner-only commands, deployment and live migration.
