# Trade finance RBAC and states
| Operation | Investor | Manager | Reviewer | Ops | Finance | Owner |
|---|---|---|---|---|---|---|
| Invest | own eligible | own eligible investor role | no | no | no | no |
| Deposit | no | own | no | no | verify policy | yes |
| Overdue fill | no | no | no | yes | no | yes |
| Overrun proposal | no | no | no | yes | no | policy |
| Overrun approval | no | no | no | no | yes | yes |
| Expense evidence | no | assigned | review | assigned | verify | yes |
| Proceeds authorization | no | no | no | propose | approve | policy |
| Cancel/refund | no | no | no | yes | no | yes |
| Resale/write-off | no | assigned proposal | verify | propose | policy | shareholder resale |
Maker-checker for approvals; role eligibility and ownership at action time. Funding/resolution proposed→approved/rejected→executed, or cancelled. Expense planned→proposed→approved/rejected→closed/cancelled. Sale proposed→confirmed/void; receipt immutable. Utilization proposed→approved/rejected→consumed/cancelled. Current SQL only planned/proposed records; all execution gated. Exact authority for regular expense/payment and resolution review requires approved policy.
