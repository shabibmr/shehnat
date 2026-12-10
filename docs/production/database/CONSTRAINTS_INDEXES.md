# Constraints and indexes
## SQL enforcement
- `CREATE UNIQUE INDEX uq_user_roles_active ON user_roles(user_id,role_id) WHERE revoked_at IS NULL`
- `CREATE INDEX ix_user_roles_role ON user_roles(role_id)`
- `CREATE INDEX ix_role_permissions_permission ON role_permissions(permission_id)`
- `CREATE INDEX ix_users_status ON users(status)`
- `CREATE INDEX ix_financial_rules_effective ON financial_rule_versions(code,status,effective_from)`
- `CREATE UNIQUE INDEX uq_primary_address ON party_addresses(party_id,address_type) WHERE is_primary AND is_active`
- `CREATE UNIQUE INDEX uq_primary_contact ON party_contacts(party_id,contact_type) WHERE is_primary AND is_active`
- `CREATE UNIQUE INDEX uq_default_bank ON party_bank_accounts(party_id) WHERE is_default AND is_active`
- `CREATE UNIQUE INDEX uq_open_application ON applications(party_id,application_type) WHERE status IN ('draft','submitted','under_review')`
- `CREATE INDEX ix_parties_status ON parties(kyc_status,status)`
- `CREATE INDEX ix_parties_residence ON parties(residence_country_id)`
- `CREATE INDEX ix_party_roles_status ON party_roles(role_code,status)`
- `CREATE INDEX ix_addresses_party ON party_addresses(party_id)`
- `CREATE INDEX ix_contacts_party ON party_contacts(party_id)`
- `CREATE INDEX ix_banks_party_status ON party_bank_accounts(party_id,verification_status)`
- `CREATE INDEX ix_party_restrictions_lookup ON party_restrictions(party_id,restriction_type,effective_from)`
- `CREATE INDEX ix_applications_queue ON applications(status,application_type,submitted_at)`
- `CREATE INDEX ix_applications_party ON applications(party_id,application_type)`
- `CREATE INDEX ix_compliance_party ON compliance_checks(party_id,check_type)`
- `CREATE INDEX ix_compliance_expiry ON compliance_checks(status,expires_at)`
- `CREATE INDEX ix_compliance_version ON compliance_checks(application_version_id)`
- `CREATE INDEX ix_country_restrictions ON country_restrictions(country_id,restriction_type,effective_from)`
Composite customer FK prevents staff parties. Immutable application snapshots and approved financial-rule triggers protect history (retirement may only change status and effective end). Check constraints enforce supported statuses, nonnegative counters and valid periods.
## Service enforcement (not implemented)
Validate role compatibility, owner self-deactivation prohibition, eligibility/age, country restrictions at submission and approval, acyclic category trees, IBAN checksum/SWIFT country, bank ownership, application version/party consistency, one-current application revision, required documents, KYC and business role activation atomicity. Check effective financial-rule overlap before approving. Shared approval engine must bind decisions to immutable versions. Privilege grants and audit log will be implemented in later migrations. Index additional foreign keys based on production workload.
