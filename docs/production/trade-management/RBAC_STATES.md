# Trade RBAC and states
| Operation | Investor | Manager | Reviewer | Ops | Finance | Owner |
|---|---|---|---|---|---|---|
| Draft listing | no | own | no | no | no | support policy |
| Review terms | no | own response | assigned | no | waiver only | yes |
| Market check | no | no | yes | no | settlement check | yes |
| Execute steps | view | own assigned | verify skip | assigned | cost approval | yes |
| View investor financials | eligible | own | authorized | authorized | authorized | authorized |
| Restricted evidence | no | own | need-to-know | need-to-know | need-to-know | need-to-know |
Target lifecycle draft→in_review→rejected/awaiting_terms/approved→live→completed; rejected/declined terms return to new draft; withdrawn before live; cancelled before goods purchased. Current SQL permits draft→in_review/withdrawn and in_review→withdrawn, with review decisions disabled. Steps pending→in_progress→done→verified, approved skip path; current SQL pending only. No direct stage updates. All production grants and domain authorization pending.
