# UAT scenarios: Admin, 15 Dec release

Run these in **staging** with synthetic people and companies only, never real money or real identity documents. For each scenario, record pass or fail, the tester, the date and any request ID shown. Status values on screen are always words.

Scenarios marked **(blocked)** need backend work listed in the root `TASKS.md` section 12a.

## A. Sign-in and session

| # | Steps | Expected |
| --- | --- | --- |
| A1 | Sign in with a staff Auth0 account that has MFA. | MFA is asked for. The review queue opens. |
| A2 | Sign in with an investor (non-staff) account. | The Admin refuses: "This account is not a staff account." |
| A3 | Open a KYC review, type a decision reason, then wait 15 minutes or revoke the session in Auth0 and click anything. | The sign-in screen appears with "Your session has ended". After signing in you are back on the same review and the reason is still there. |
| A4 | Sign out and sign in again. | Unsent drafts are gone. |
| A5 | Open a review link directly while signed out. | After signing in, that review opens, not the queue. |

## B. Review queue

| # | Steps | Expected |
| --- | --- | --- |
| B1 | Assign an unassigned item to yourself. | "Assigned to" shows **You**; **Open review** appears. |
| B2 | Two reviewers click **Assign to me** on the same item at once. | One succeeds. The other sees "Someone else changed this record. Reload and try again." |
| B3 | Unassign. | The item shows **Unassigned** again. |
| B4 | **(blocked)** Assign to another active reviewer. | That reviewer sees it as theirs. |

## C. Investor KYC

| # | Steps | Expected |
| --- | --- | --- |
| C1 | Synthetic investor registers and submits KYC; reviewer opens it. | Details show countries by name; both documents open. |
| C2 | Record identity, address and sanctions checks. | Each appears in the checks table with result and time. |
| C3 | Approve. | The investor can invest; the item leaves the queue. |
| C4 | **(blocked)** Return with a reason; investor fixes and resubmits. | The application is back in the queue, unassigned, with its earlier return in history. |
| C5 | **(blocked)** Reject. | The Final warning is shown before confirming; the investor cannot resubmit. |
| C6 | **(blocked)** Owner reopens the rejected registration with a reason. | It returns to review. A reviewer cannot reopen it. |
| C7 | Try to open a document of a registration you are not assigned to. | Access is refused and no file is shown. |

## D. Deal Broker registration

| # | Steps | Expected |
| --- | --- | --- |
| D1 | Synthetic company Deal Broker submits; reviewer opens it. | Trading name, country by name, registration number, activities, experience and previous shipments are shown. The trading profile downloads. |
| D2 | Individual trader (no registration number). | Shows "Not given (individual trader)". |
| D3 | **(blocked)** Reviewer approves with the default exposure limit filled in. | Approved without an owner step; the Deal Broker can list. |
| D4 | Enter an exposure limit with 3 decimals. | The field shows an error and it is not sent. |
| D5 | **(blocked)** Owner changes a Deal Broker's exposure limit. | A reviewer cannot change it. |

## E. Listing review

| # | Steps | Expected |
| --- | --- | --- |
| E1 | Open a submitted Listing. | Terms, parties, totals and each Shipment's Step plan are shown. A plan total that differs from the funding target is flagged. |
| E2 | Approve without a market assessment. | Refused with a plain-language message. |
| E3 | Record an acceptable market assessment, then approve. | Approved; escrow is created; the Listing awaits the Deal Broker deposit. |
| E4 | **(blocked)** Return; Deal Broker edits and resubmits. | Back in review with a new revision. |
| E5 | **(blocked)** Reject. | Final; the Deal Broker must create a new Listing. |

## F. Shareholder Listing **(blocked)**

| # | Steps | Expected |
| --- | --- | --- |
| F1 | Owner marks an approved investor as a Shareholder. | Recorded in the audit log. |
| F2 | During a Listing review, record that the Buyer is that Shareholder. | The review shows "Shareholder Listing". |
| F3 | Finance sets a Deposit waiver; approve. | The waiver locks; on going live the treasury stand-in Contribution (20%) is created and no deposit is taken. |
| F4 | Investors view the Listing. | They see "Shareholder Listing" and "deposit waived", but not which Shareholder. |
| F5 | Try a Deposit waiver when the Buyer is not a Shareholder. | Refused. |

## G. Settings and access

| # | Steps | Expected |
| --- | --- | --- |
| G1 | Staff without `settings.manage`. | No Settings link; the settings URL shows an access error. |
| G2 | Owner opens Settings. | Settings grouped by category, read-only. |
| G3 | **(blocked)** Owner edits blocked countries, prohibited goods, categories and the default exposure limit. | Each change is audited; a blocked country is refused at the next submission. |

## H. Accessibility and browsers

| # | Steps | Expected |
| --- | --- | --- |
| H1 | Use every screen with the keyboard only. | Every action is reachable; focus is visible; opening a page puts focus on its heading. |
| H2 | Screen reader (NVDA or VoiceOver) on the queue and a review. | Buttons name their item ("Open review: Identity KYC 0190a…"); field errors are read with the field. |
| H3 | Repeat B1, C1 and E1 in current Chrome, Edge, Safari and Firefox. | Same result. |

## Sign-off

| Role | Name | Date | Signature |
| --- | --- | --- | --- |
| Owner | | | |
| Reviewer | | | |
