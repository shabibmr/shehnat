# Common services — migration 003 (draft implementation)
16 new tables; 37 physical definitions of 74 logical tables. Apply after 001 and 002. Seed 001 then 002; smoke test on disposable PostgreSQL 18. Existing production documents remain historical; this package extends them.
- [Functional specification](FUNCTIONAL.md)
- [Approval engine](APPROVAL_ENGINE.md)
- [Document security](DOCUMENT_SECURITY.md)
- [API contract](API.md)
- [Data dictionary](DATA_DICTIONARY.md)
- [ERD](ERD.md)
- [Constraints and indexes](CONSTRAINTS_INDEXES.md)
- [RBAC and state transitions](RBAC_STATES.md)
- [Test specification](TESTS.md)
- [Deployment and open items](DEPLOYMENT.md)
Status: authored, not executed. No application server, worker, object storage or auth integration is implemented. Draft workflow seeds are not published by deployment. No production onboarding or funds until domain integration and acceptance.
