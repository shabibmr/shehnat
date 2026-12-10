# Financial entity relationships
```mermaid
erDiagram
 PARTIES ||--o{ LEDGER_ACCOUNTS : owns
 LEDGER_ACCOUNTS ||--o{ LEDGER_ENTRIES : receives
 LEDGER_TRANSACTIONS ||--o{ LEDGER_ENTRIES : posts
 LEDGER_TRANSACTIONS o|--o| LEDGER_TRANSACTIONS : reverses
 PARTIES ||--o{ FUND_HOLDS : holds
 LEDGER_ACCOUNTS ||--o{ FUND_HOLDS : wallet
 LEDGER_ACCOUNTS ||--o{ FUND_HOLDS : restricted
 LEDGER_TRANSACTIONS ||--o| FUND_HOLDS : establishes
 LEDGER_TRANSACTIONS o|--o| FUND_HOLDS : resolves
 PARTIES ||--o{ PAYMENT_REQUESTS : initiates
 PAYMENT_REQUESTS ||--o{ PAYMENT_TRANSACTIONS : records
 PAYMENT_TRANSACTIONS o|--o{ PAYMENT_WEBHOOK_EVENTS : reconciles
 LEDGER_TRANSACTIONS o|--o| PAYMENT_TRANSACTIONS : credits
 PARTIES ||--o{ WITHDRAWALS : requests
 PARTY_BANK_ACCOUNTS ||--o{ WITHDRAWALS : destination
 FUND_HOLDS ||--o| WITHDRAWALS : secures
```
Listing escrow foreign key and withdrawal approval subject are deferred until relevant domain integration.
