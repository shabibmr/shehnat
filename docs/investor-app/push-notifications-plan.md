# Investor app: push and local notifications

## What exists today
- The app has a notification inbox with fixed wording and tap targets; Firebase is used for sign-in only.
- The server records notices and has a send-to-provider outline, but no device registration and no push sender.
- Its background worker refuses to run on a deployed server, so **push needs server work too**.
- FCM push (POL-15) and a staging worker (WORKER-AUTH) are already approved in your decisions file.

## Use cases
- Identity check: submitted, approved, rejected, returned. Registration reopened.
- Investments: listing approved, funded, withdrawn, review closed; contribution refunded.
- Shipments: activated, step started, completed, verified, delayed, delay resolved, schedule changed.
- Money: withdrawal requested, in review, approved, rejected, paid, failed; top-up credited or reversed.
- Expenses, cost overruns and use of proceeds: proposed, approved, rejected, cancelled, closed.
- Deal Broker application notices are shown if received; nothing new is built on the Deal Broker side.
- Local only: show a push while the app is open; remind before ID expiry and before a followed deal's funding date.

## Local notifications (Android and iOS notification centre)
- Shown for: a push arriving while the app is open, a new inbox item found while the app is running, and scheduled reminders.
- Scheduled reminders appear even if the app is closed. Other news reaching a closed app needs push.
- The same notice is shown only once, whether it came by push or from the inbox; sign-out clears them all.
- One shared tap handler serves local and push notifications.

## Which screen each notification opens
- Identity check, registration reopened: `/kyc/status`; ID expiry reminder: the same.
- Listing approved or review closed, funding date reminder: that opportunity, `/opportunities/:id`.
- Listing funded or withdrawn, shipment, expense, overrun and proceeds notices: that holding, `/portfolio/:id`.
- Top-up: `/wallet/add`. Withdrawal: `/wallet/withdraw`. Refund: `/wallet`.
- Anything else, or a missing or unknown record: `/profile/notifications`.
- Opening a specific record needs the server to send its ID with the notice (an ID only); this is added in steps 6 and 7.

## Behaviour
- Tapping a notification opens its screen above, whether the app was open, in the background or closed; sign-in comes first.
- Lock-screen text is the fixed wording only: no amounts, names or bank details.
- Permission is asked after sign-in, with a one-line reason; refusing leaves the inbox working.
- Settings has on/off per group (identity, investments, shipments, money) and a link to system settings.
- Sign-out removes the device; demo mode never registers one.
- Unread count shows on the bell and, where supported, the app icon.

## Steps
1. Branch `feat/investor-push-notifications` from `ui-by-claude` in its own worktree, with a draft PR into `ui-by-claude`. Check: PR shows only this work.
2. App module under `features/notifications`: push service, local service, permission service, router, preferences; each replaceable in tests. Check: unit tests.
3. Android: notification permission, channels, icon, scheduled reminders that survive a restart. Check: build and device test.
4. iOS: push entitlement, background mode, delegate setup. Check: build; real delivery needs your Apple key.
5. Web: service worker under `/investor/`, public web push key added to the build config and its checks. Check: push in Chrome.
6. Server: device token and preference storage (new migration, number checked against open PRs), register/remove endpoints, consent record. Check: database and API tests.
7. Server: FCM sender with retry and dead-token cleanup, and the staging worker. Check: tests with a fake sender.
8. Full check: analyze, app and server tests, Android, iOS and web builds, one real push end to end.
9. Review, let CI run once on the final commit (earlier commits use `[skip ci]`), then merge into `ui-by-claude`.

## Needed from you
- Apple Developer access and a push (APNs) key; without them iOS delivery stays untested.
- In Firebase `shehnat-staging`: Android and iOS apps, the web push key, and a server credential kept outside the code.

## Assumptions to correct
- Server changes are in scope, not only the app.
- Nothing is deployed to staging or the live web site as part of this.
- Merging into `ui-by-claude` also adds this to PR #229 (into `manual-test`).
- The untracked folders in the `ui-by-claude` checkout stay untouched.

## As built
- Code: `production/investor/lib/features/notifications/`, `production/backend/src/{push,push-worker,fcm}.ts`, migration 234.
- Funding date reminders cover deals the investor has money in (there is no follow feature).
- Permission is handled inside the push and local services, not a separate service.
- On the web there is no in-page pop-up; the browser notification appears from the service worker.
- App icon badge is set on iOS when a local notification is shown; Android launchers manage their own.
- `firebase_messaging` is pinned to 17.1.0 to match the Firebase iOS SDK used by `firebase_auth`.
- Shipment notices go to the Deal Broker and, through migration 235, to every investor with unrefunded money in the deal. Expense notices still go to the Deal Broker only.

## To switch on (staging)
- Apply migrations 234 and 235.
- Create a worker login in `shehnat_outbox_worker` and another in `shehnat_push_worker`.
- Provide `worker.env` (`WORKER_DATABASE_URL`), `push.env` (`PUSH_DATABASE_URL`) and the FCM service account file.
- Start with `docker compose --profile workers up -d`.
- App builds: add `FIREBASE_VAPID_KEY` to the web options; upload the APNs key in Firebase.
