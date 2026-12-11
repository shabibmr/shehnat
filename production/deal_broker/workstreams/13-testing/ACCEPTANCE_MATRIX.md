# Deal Broker release acceptance matrix

All entries below are pending until evidenced against the integrated commit.
Use synthetic identities A and B, isolated staging storage, approved test
configuration, and a disposable database. Never run financial write tests
against production. Do not publish tokens, real documents, bank details or
full API response bodies in logs.

| Task | Required evidence |
|---|---|
| DBR-100 | All feature domain/BLoC tests; stale request races; exact minor-unit calculations; passing test report |
| DBR-101 | 360/400/840/1440 logical widths; loading/error/empty states; complete forms; no layout overflow |
| DBR-102 | Register → KYC → independent Admin approval → listing draft → review → funding → execution → expense → sale/receipt → settlement (when enabled) |
| DBR-103 | Token expiry, logout, revoked lease, account switch, stale requests, direct links, HTTPS and no cross-origin redirect |
| DBR-104 | Actor B cannot read/write actor A listing, shipment, evidence, wallet, receipt or withdrawal; denied requests leave state unchanged |
| DBR-105 | Concurrent same-key retry yields one journal/request; changed payload rejected; different keys cannot overspend; reconcile exact cents and holds |
| DBR-106 | English/Arabic complete translation, RTL, large text, focus traversal, screen reader, contrast and touch targets on real devices |
| DBR-107 | Isolated staging project, migration history, HTTPS, restricted runtime roles, scanner/storage, synthetic accounts and health check |
| DBR-108 | macOS simulator build, physical iOS device test, approved signing and TestFlight evidence |
| DBR-109 | Android debug build, physical device test, approved release signing and internal distribution |
| DBR-110 | Independent Broker/Admin/Investor end-to-end UAT and owner sign-off |
| DBR-111 | Approved release commit, rollback rehearsal, operational alerts, support contacts, handover and explicit release authorization |

## Negative integration cases (not executed)

- Unauthenticated protected endpoints reject access; expired/revoked identity
  cannot recover old results. Staff-only endpoints reject customer tokens.
- Two unrelated brokers exercise known owned IDs across listing and shipment
  detail, funding, sales, expenses, documents, withdrawal and settlement.
  A random missing ID alone does not prove ownership isolation.
- Incomplete KYC, returned and rejected applications, blocked countries,
  restricted accounts and stale listing revisions fail closed.
- Deposit, expense, receipt, proceeds and withdrawal: timeout after server
  commit, original-key replay, changed-payload conflict, concurrent requests,
  insufficient funds and rejected financial gates.
- Confirmed journal entries conserve money; holds are not deducted twice;
  approval is not external payment. Test rollback on partial failure.
- Missing/wrong-owner/wrong-type/quarantined evidence cannot satisfy a required
  document. No public storage URLs or raw credentials.
- Settlement readiness is diagnostic only until approved rule and posting
  contracts exist. No synthetic distribution may be described as posted.

## Local verification

Run from production/deal_broker:
```sh
bash scripts/verify-release.sh web
bash scripts/verify-release.sh android
# macOS only
bash scripts/verify-release.sh ios
```

Existing CI remains the integration authority. Record commit SHA, toolchain,
test totals, workflow run URL, target build and failure logs after sanitizing.
A debug APK or unsigned simulator build does not establish release readiness.

## Release stop conditions

Stop for any failed security or financial test, missing approved financial
rule, missing signing or provider credentials, unverified migrations,
unresolved P0/P1 defect, incomplete cross-role UAT, or absent owner approval.
No gate activation or deployment is performed by this branch.
