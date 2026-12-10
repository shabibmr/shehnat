# Trade ERD
```mermaid
erDiagram
 PARTIES ||--o{ LISTINGS : manages
 LISTINGS ||--o{ LISTING_VERSIONS : revisions
 LISTINGS ||--o| LEDGER_ACCOUNTS : escrow
 LISTING_VERSIONS ||--o{ LISTING_PARTIES : counterparties
 LISTING_VERSIONS ||--o| LISTING_DEPOSIT_WAIVERS : proposes
 LISTING_VERSIONS ||--o{ LISTING_MARKET_ASSESSMENTS : assesses
 LISTINGS ||--o{ LISTING_STATUS_HISTORY : tracks
 LISTING_VERSIONS ||--o{ SHIPMENTS : contains
 SHIPMENTS ||--o{ SHIPMENT_ITEMS : goods
 SHIPMENTS ||--o{ SHIPMENT_STEPS : plan
 SHIPMENTS ||--o{ SHIPMENT_STAGE_HISTORY : milestones
 SHIPMENT_STAGES ||--o{ SHIPMENT_STAGE_HISTORY : defines
 STEP_TEMPLATES ||--o{ STEP_TEMPLATE_ITEMS : defines
 STEP_TEMPLATE_ITEMS o|--o{ SHIPMENT_STEPS : copied
 SHIPMENT_STEPS ||--o{ SHIPMENT_STEP_REQUIREMENTS : requires
 SHIPMENTS ||--o{ SHIPMENT_PLAN_CHANGES : proposes
```
Approved version composite FK ensures listing ownership. Future typed approvals/documents not yet linked.
