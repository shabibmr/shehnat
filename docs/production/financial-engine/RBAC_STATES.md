# Financial access and state transitions
| Operation | Customer | Reviewer | Ops | Finance | Owner |
|---|---|---|---|---|---|
| Wallet statement | own | no | no | authorized review | authorized review |
| Top-up/withdraw request | own eligible | no | no | no | no |
| Withdrawal approval | no | no | no | under policy | under policy |
| Treasury/reconciliation | no | no | no | authorized | authorized |
| Reserve movement | no | no | no | no | owner only |
| Posting/reversal | no raw access | no | domain only | domain only | domain only |
Ledger building→posted within transaction, never reopened. Hold held→released/consumed. Payment pending→processing→credited/failed/expired/review subject to verified provider finality. Withdrawal pending→approved/rejected→processing→paid/failed/review, cancellation only before irrevocable payout. Actual credit and withdrawal transitions gated in SQL until future adapter. Authorization matrix is draft and not granted by migration.
