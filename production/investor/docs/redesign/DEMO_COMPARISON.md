# Demo and Normal mode differences

IR-15.01. Compared from source (`lib/demo/`, `lib/app.dart`, the screens) and the demo widget tests, not on a device. Demo runs the same screens; only the data behind them differs.

| Area | Difference in Demo | Why | Owner / state |
| --- | --- | --- | --- |
| Entry | Only after real sign-in, from the Home invitation or the Profile switch | POL-16 | Decided |
| Identity check | The demo investor is already verified, so there is no registration or verification journey; the demo refuses those commands | Owner decision (GAP-080) | Decided |
| Data | Made-up records in this device's storage, per signed-in account; time and other investors are simulated | POL-16 | Decided |
| Money | Deposits, investments, withdrawals and payouts complete by simulation | No real money | Decided |
| File choosing | A built-in sample document is used; your own files are never opened | Safety | Stream D |
| Legal documents | Sample text marked "It is not a legal agreement" | No approved text | Owner / compliance |
| Downloads | Statement files are generated on the device | No server | Stream D |
| Equity | Sample records shown to the demo investor | Shows the screens | Stream D |
| Sign out, reset | Profile adds **Reset demo**; data is reset only by that button | POL-16 | Decided |
| Labelling | A small "Demo" tag stays above every demo screen (`lib/demo/demo_tag.dart`). | The banner removed on 16 December 2026 (`2f2b69bc`) is replaced by a smaller tag | Decided by the owner, 24 December 2026 |

Route coverage: every signed-in route loads in the demo (`test/demo/demo_widget_test.dart`). No route or read the app calls was found missing from the demo. Not checked on a device or a hosted origin (GAP-084, GAP-085).
