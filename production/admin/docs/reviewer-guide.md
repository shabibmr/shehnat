# Reviewer guide (Shehnat Admin)

For staff who review Investor KYC, Deal Broker registrations and Listings. The terms used here are defined in [GLOSSARY.md](../../../GLOSSARY.md).

Status on 2026-12-10: items marked **(coming)** need backend work that is not in staging yet (root `TASKS.md` section 12b).

## 1. Taking work from the queue

1. Open **Review queue**. It lists every pending approval you may review, oldest first.
2. Choose **Assign to me** on a row. Only the assigned reviewer can open and decide it.
3. Choose **Open review**. If you cannot finish, choose **Unassign** so someone else can take it.
4. **(coming)** Owners and reviewers can assign an item to another active reviewer or the owner.

If you see "Someone else changed this record. Reload and try again.", reload the page. Someone else acted on the item and your view is out of date. Nothing you submitted was applied.

## 2. Return or Reject?

| | **Return for changes** | **Reject** |
| --- | --- | --- |
| Meaning | "Fix this and send it again." | "No, for good." |
| Applicant can resubmit | Yes, as often as needed | No |
| Reason | Required. Say exactly what to fix. | Required. Say why. |
| Undo | Not needed | Only the owner can reopen a rejected registration, with a reason **(coming)**. A rejected Listing cannot be reopened; the Deal Broker lists again from scratch. |

When in doubt, **Return**. Reject only when no edit could make the application acceptable, for example a blocked country, a prohibited good, or a sanctions match you have confirmed.

The Admin shows a **Final** warning whenever Reject is selected, and every decision needs a second click to confirm.

To audit earlier actions on an Investor or Deal Broker registration, choose **Show history** and then **Older actions**. Use **Newer actions** to step back or **Latest actions** to return to the newest records.

## 3. Investor KYC

1. Read the submitted details. Countries are shown by name.
2. Open each document. Every view is recorded in the audit log.
3. Record a result and notes for identity and address. Run the sanctions lookup manually, then record its result and reference. New checks expire after seven days. Approval requires the latest check of each type on this revision to be a current pass, with a lookup reference for sanctions.
4. Decide: approve, return or reject.

## 4. Deal Broker registration

1. Read the trading details: name, registration country and number (empty for an individual trader), activities, experience and previous shipments.
2. Download the trading profile document.
3. Tick **Trading evidence verified** only after you have checked the evidence.
4. On approval, set the **Exposure limit**: the most this Deal Broker may have at stake across their Listings. **(coming)** The platform default will be filled in, and only the owner can change it.

## 5. Listing review

1. Check the **Terms**, the **Parties and totals**, and each Shipment's goods and Step plan. If the panel says the plan total does not equal the funding target, Return the Listing unless the difference is explained.
2. Record a **market assessment**: today's market price for the goods, an outcome, and your reasoning. Approval needs an acceptable assessment and an effective financial rule.
3. Decide: approve, return or reject. Approval opens the Listing's escrow and waits for the Deal Broker deposit.
4. **Revised terms** (not yet built): instead of returning a Listing, you will be able to propose changed terms for the Deal Broker to accept.

## 6. Shareholder Listings **(coming)**

- If the Buyer is a Shareholder, record which Shareholder during the Listing review. The Deal Broker does not choose this.
- Owner or finance may set a **Deposit waiver** during the review, but only when the Buyer is a Shareholder. It is all or nothing, and it locks when the Listing is approved.
- Investors see that a Listing is a Shareholder Listing, and whether the deposit was waived, but never which Shareholder.
- In production these rules stay switched off until the money rules and the Sharia view are signed off.

## 7. If your session ends mid-review

Sign-in lasts only a short time. If it ends, the Admin shows the sign-in screen on the same page. Anything you typed (decision reasons, check notes, market assessment, exposure limit) stays in this browser tab until you submit or sign out. Sign in again and carry on.

Signing out clears every unsent draft.
