# Manual bank money movement until a payment gateway is ready

Status: accepted
Date: 2026-12-14

## Context

No payment or payout provider has been selected, so Wallets cannot be funded or paid out. The backend has only a verification interface for provider events, and the database refuses any withdrawal status beyond `approved`.

## Decision

Until a gateway is ready, staff record bank transfers in the Admin. **No entry moves money until a second, different staff member approves it.**

### Money in (Top-up)

1. Finance or the owner records: party, amount in USD, company receiving account, bank reference, payer name, date received and proof.
2. A different finance user or the owner approves or rejects, with a reason on rejection.
3. Approval credits the party's Wallet in the same transaction as the ledger posting, audit record and notification.

The party is any approved Investor or Deal Broker, including one who is a Shareholder. Treasury and Reserve fund funding are not covered.

### Money out (Withdrawal)

1. The party requests; the amount is held at once (built).
2. Finance approves, and the owner also for USD 10,000 and above (built).
3. A finance user claims the Withdrawal before sending anything. It becomes `processing`, so nobody else can pay or reject it. The claimant, or the owner, may release the claim if no money was sent.
4. The claimant sends the transfer at the bank, then records the bank reference, date sent and proof.
5. A different finance user or the owner confirms. The held amount leaves the ledger and the Withdrawal becomes `paid`.
6. If the transfer fails or is returned before confirmation, staff record the failure, a second person confirms, and the held amount returns to the Wallet.
7. A failure reported by mistake may be dismissed, with a reason, by the owner only, including the owner's own report. The send then stands and still needs confirmation by someone other than the sender. Releasing a claim is not a new approval and is not announced as one.

Claiming, recording and confirming come after approval and do not replace it. A claimed Withdrawal cannot be rejected.

### Rules

- The person who records an entry can never approve or confirm it. This is enforced in the database, not only in the Admin.
- A bank reference on a receiving account is credited once, using the existing incoming-payment claim registry shared with Shipment receipts. A claim is never changed: when a reversed reference is credited again, the new payment is registered beside the original claim.
- Posted entries are never edited or deleted. A mistake is corrected by a reversal, itself recorded by one person and approved by another. A reversal cannot make a Wallet negative.
- Staff cannot debit a Wallet for a Withdrawal the party did not request.
- Country, KYC, restriction and eligibility checks run when an entry is recorded and again when it is approved. For money out they run at the claim and at confirmation as paid; recording a transfer that has already left is not refused.
- A new setting, `finance.manual_bank_enabled`, is off by default. Money out also needs the existing `finance.withdrawal_requests_enabled`. Neither switch turns on investing.
- Manual Top-ups are stored as payment records with provider code `manual_bank`, so history and reconciliation stay the same when a gateway replaces them.

### Confirmed details (2026-12-14)

- A Top-up of USD 10,000 or more needs the owner as approver, matching Withdrawals, so finance records it.
- The amount that actually arrives in the company account is credited. Bank charges taken before arrival are the party's cost, unlike gateway fees.
- Only transfers from an account in the party's own name are credited. Third-party transfers are returned. The approver confirms from the proof that the name on it is the account holder's own, and the confirmation is stored; there is no automatic name match (2026-12-14, issue #136).
- Only USD receipts are recorded.
- If a wrong credit has already been spent, it is escalated to the owner, with no automatic recovery or block. The reversal stays pending and the reversal list marks it as short; nobody, the owner included, can take a Wallet negative (issue #136).

## Consequences

- This departs from the GLOSSARY definitions of Top-up and Withdrawal, which require a gateway. The GLOSSARY must be updated to describe this interim route.
- Parties need a verified bank account. No code was found that adds or verifies one, so it is part of this work.
- A second eligible staff member must be available, and at USD 10,000 and above that includes the owner.
- Real use depends on legal confirmation that the platform may hold client funds. Manual handling does not remove that requirement. Until then, use synthetic data only.
- Settlement and profit distribution are not addressed.
- Retiring this route later means turning the setting off; its records and ledger entries remain.

## Related

ADR [0012](0012-shared-approvals.md), [0014](0014-wallet-escrow-accounts.md), [0016](0016-document-management.md), [0020](0020-ledger-posting-and-reversal.md). Tasks: [MANUAL_BANK_TASKS.md](../production/financial-engine/MANUAL_BANK_TASKS.md).
