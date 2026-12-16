# Batch 2 candidate migration reservations

After PR #86 merged at fda26c2b1eafcd13b22e168b5642a9df522dc7db, the provisional Batch 2 identities 096–102 sort before merged Batch 1 migrations 110–131. The append-only planner correctly rejects such a gap. On the combined, unapplied candidate only, reserve 132–138 in original dependency order. Every SQL blob is preserved exactly; original workstream branches remain intact. No merged migration is renamed or edited. Inspected Admin and Broker integration and source candidates have no 132–138 collision. An operator-verified applied inventory remains mandatory before any live migration; this is not evidence of deployed history or authorization to execute it.

| Original candidate | Combined reservation | Blob SHA |
|---|---|---|
| 096_legal_consent_commands.sql | 132_legal_consent_commands.sql | 569d72470976a5ae2cd4d49b741fa24c92fe56f4 |
| 097_payment_diagnostic_evidence.sql | 133_payment_diagnostic_evidence.sql | d5dbcb88890849edee46c2f200a473a00c8a7212 |
| 098_own_effective_legal_consent.sql | 134_own_effective_legal_consent.sql | 2fcadb2746e186d1d6c3e4304d64d55392f3da80 |
| 099_own_legal_consent_history.sql | 135_own_legal_consent_history.sql | 56000304149fbed18f3437fac5d8d228e00050b4 |
| 100_legal_document_lifecycle.sql | 136_legal_document_lifecycle.sql | e3a6c64a4b13dcd7f4123e98d020218f96aada01 |
| 101_common_service_command_receipts.sql | 137_common_service_command_receipts.sql | 4652cda0731e7eea44a531612ed2069cb56a77d8 |
| 102_own_application_comment_history.sql | 138_own_application_comment_history.sql | f19cc864db34710ed4473a700c395b2c34d14186 |
