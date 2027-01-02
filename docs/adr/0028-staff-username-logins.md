# Staff sign in with a username and password held by Firebase

Status: accepted
Date: 2027-01-02

## Context

Staff could only be created from the command line and could only sign in with Google. The owner wants to create staff in Admin and give them a username and password.

## Decision

1. **Firebase keeps the passwords.** Shehnat never stores or logs them, and `users.password_hash` stays unused. Firebase already handles sessions, attempt limits and the authenticator app. Google sign-in stays available.
2. **A username is a hidden email address.** Firebase needs an email, so `ahmed.ops` becomes `ahmed.ops@staff.shehnat.invalid`, which can never receive mail. No screen shows it. A username cannot be changed.
3. **Only the owner creates staff and resets passwords**, and nobody can create an owner or reset an owner's password from Admin. The database enforces this and audits each request with a reason.
4. **The creator chooses the first password and it stays valid.** Staff may change it themselves. That change goes straight to Firebase and is not in the Shehnat audit log.
5. **The API holds its own Firebase key**, separate from the push worker's, limited to managing logins.

## Consequences

- Whoever typed a password knows it until the staff member changes it, so until then the audit log cannot fully prove who acted.
- The API key could also change Investor logins, so it must be guarded like a database credential.
- After a reset, an open session can last up to 15 minutes. Suspending the person stops access on the next request.
- There is no "forgot password" email. The owner resets it.
