# Entity relationships
```mermaid
erDiagram
 USERS ||--o| PARTIES : owns
 USERS ||--o{ USER_ROLES : assigned
 ROLES ||--o{ USER_ROLES : includes
 ROLES ||--o{ ROLE_PERMISSIONS : grants
 PERMISSIONS ||--o{ ROLE_PERMISSIONS : included
 PARTIES ||--o{ PARTY_ROLES : holds
 PARTIES ||--o| MANAGER_PROFILES : trades
 PARTIES ||--o{ PARTY_ADDRESSES : resides
 PARTIES ||--o{ PARTY_CONTACTS : contacts
 PARTIES ||--o{ PARTY_BANK_ACCOUNTS : owns
 PARTIES ||--o{ PARTY_RESTRICTIONS : restricted
 PARTIES ||--o{ APPLICATIONS : submits
 APPLICATIONS ||--o{ APPLICATION_VERSIONS : revisions
 PARTIES ||--o{ COMPLIANCE_CHECKS : screened
 APPLICATION_VERSIONS o|--o{ COMPLIANCE_CHECKS : evidence
 COUNTRIES ||--o{ COUNTRY_RESTRICTIONS : restricted
```
## Future logical finance/trade
```mermaid
erDiagram
 PARTIES ||--o{ LISTINGS : manages
 LISTINGS ||--o{ LISTING_VERSIONS : terms
 LISTINGS ||--o{ SHIPMENTS : contains
 SHIPMENTS ||--o{ SHIPMENT_STEPS : executes
 SHIPMENTS ||--o{ SHIPMENT_EXPENSES : incurs
 SHIPMENTS ||--o{ SHIPMENT_SALES : sells
 LISTINGS ||--o{ CONTRIBUTIONS : funded
 LISTINGS ||--o{ SETTLEMENTS : settles
 SETTLEMENTS ||--o{ SETTLEMENT_VERSIONS : proposes
 SETTLEMENT_VERSIONS ||--o{ SETTLEMENT_ALLOCATIONS : allocates
 LEDGER_TRANSACTIONS ||--o{ LEDGER_ENTRIES : posts
 LEDGER_ACCOUNTS ||--o{ LEDGER_ENTRIES : receives
```
Future cardinalities are conceptual and subject to physical design. See data dictionary for exact foreign keys.
