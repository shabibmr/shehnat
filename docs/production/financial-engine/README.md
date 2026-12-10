# Financial engine — migration 004
Nine new tables; 46 physical definitions of 74 logical tables. Ledger posting function, derived balances, immutable journals, exact reversal, hold validation and provider-independent payment scaffolding. No live payment credit or withdrawal execution enabled.
- [Functional](FUNCTIONAL.md)
- [Ledger contract](LEDGER.md)
- [Payments and withdrawals](PAYMENTS.md)
- [Data dictionary](DATA_DICTIONARY.md)
- [ERD](ERD.md)
- [Constraints and indexes](CONSTRAINTS_INDEXES.md)
- [API](API.md)
- [RBAC and states](RBAC_STATES.md)
- [Tests](TESTS.md)
- [Deployment](DEPLOYMENT.md)
Migration and tests authored, not run on PostgreSQL. See deployment gates.
