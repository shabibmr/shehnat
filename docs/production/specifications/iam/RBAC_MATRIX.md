# RBAC matrix — initial
| Operation | Customer | Reviewer | Operations | Finance | Owner |
|---|---|---|---|---|---|
| Own profile and application | own | — | — | — | — |
| Review applications | — | assigned | — | — | yes |
| View sensitive KYC | own | need-to-know | — | limited | need-to-know |
| Grant staff roles | — | — | — | — | yes |
| Change settings/categories | — | — | — | — | yes |
| Mark shareholder | — | — | — | — | yes |
| Investment/listing | active capacity | — | — | — | — |
| Verify bank destination | own submit | — | — | yes | yes |
| Read audit | — | — | — | — | yes |
Deny by default. Staff permissions are separate from party capacities. Ownership and approval assignment checks mandatory beyond RBAC. No user may approve their own settlement. Seed grants are initial; future financial permissions require review.

The columns are the built-in roles. The owner can also make custom roles (ADR 0028). A custom role does only what its ticks say: review or approve applications, review or approve listings, verify bank accounts, Treasury (as Finance), and Shipment operations (as Operations). A custom role may instead tick Manage staff: its holder grants roles and manages staff only within their own access, never with approving, bank, Treasury or Shipment work (ADR 0028).
