# Data validation
| Entity | Rules |
|---|---|
| users | normalized valid email, password policy, account/status allowlist |
| party | trimmed names, valid DOB, approved KYC requires identity completeness, minimum age checked at submission and approval |
| addresses | active ISO country, required line/city; one active primary per type |
| contacts | E.164 mobile/telephone, valid email; verify ownership before marking verified |
| banks | IBAN checksum where relevant, SWIFT country matches bank country, holder name review, encryption and keyed fingerprint, one active default |
| applications | valid type, one open per type, immutable sequential revision, document versions and required acknowledgement, reject reason |
| compliance | party and application version must correspond, result and expiry validated |
| settings | declared JSON type, key-specific bounds, locked keys immutable |
| financial rules | unique revision, nonoverlapping effective approved policy, immutable parameters, approved calculation version |
| categories | no self-reference or cycles; unique stable code |
| restrictions | valid effective dates and scope; check at action time |
Checks involving multiple records require atomic service validation; DB constraints alone are insufficient.
