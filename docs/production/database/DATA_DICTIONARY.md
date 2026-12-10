# Data dictionary — migrations 001 and 002
Canonical source: SQL migrations. All fields not explicitly NOT NULL are nullable. PKs are implicitly non-null. Encrypted snapshots replace the earlier proposed plaintext JSONB to protect identity data.

## users
| Column | SQL definition |
|---|---|
| `id` | `uuid PRIMARY KEY DEFAULT uuidv7()` |
| `email` | `varchar(254) NOT NULL CHECK (email = lower(btrim(email)) AND length(email)>0)` |
| `password_hash` | `text NOT NULL CHECK (length(password_hash)>0)` |
| `account_type` | `text NOT NULL CHECK (account_type IN ('customer','staff'))` |
| `status` | `text NOT NULL CHECK (status IN ('pending_verification','active','suspended','disabled'))` |
| `email_verified_at` | `timestamptz` |
| `failed_login_count` | `integer NOT NULL DEFAULT 0 CHECK (failed_login_count >= 0)` |
| `locked_until` | `timestamptz` |
| `last_login_at` | `timestamptz` |
| `password_changed_at` | `timestamptz` |
| `token_version` | `integer NOT NULL DEFAULT 1 CHECK (token_version > 0)` |
| `created_at` | `timestamptz NOT NULL DEFAULT now()` |
| `updated_at` | `timestamptz NOT NULL DEFAULT now()` |
| `version` | `integer NOT NULL DEFAULT 1 CHECK (version > 0)` |

Table constraints:
- `UNIQUE (email)`
- `UNIQUE (id,account_type)`

## roles
| Column | SQL definition |
|---|---|
| `id` | `uuid PRIMARY KEY DEFAULT uuidv7()` |
| `code` | `varchar(50) NOT NULL UNIQUE` |
| `name` | `varchar(100) NOT NULL` |
| `description` | `text` |
| `is_system` | `boolean NOT NULL DEFAULT false` |
| `is_active` | `boolean NOT NULL DEFAULT true` |
| `created_at` | `timestamptz NOT NULL DEFAULT now()` |


## permissions
| Column | SQL definition |
|---|---|
| `id` | `uuid PRIMARY KEY DEFAULT uuidv7()` |
| `code` | `varchar(100) NOT NULL UNIQUE` |
| `name` | `varchar(150) NOT NULL` |
| `module` | `varchar(50) NOT NULL` |
| `description` | `text` |
| `created_at` | `timestamptz NOT NULL DEFAULT now()` |


## role_permissions
| Column | SQL definition |
|---|---|
| `id` | `uuid PRIMARY KEY DEFAULT uuidv7()` |
| `role_id` | `uuid NOT NULL REFERENCES roles(id) ON DELETE RESTRICT` |
| `permission_id` | `uuid NOT NULL REFERENCES permissions(id) ON DELETE RESTRICT` |
| `assigned_at` | `timestamptz NOT NULL DEFAULT now()` |
| `assigned_by` | `uuid REFERENCES users(id) ON DELETE RESTRICT` |

Table constraints:
- `UNIQUE (role_id,permission_id)`

## user_roles
| Column | SQL definition |
|---|---|
| `id` | `uuid PRIMARY KEY DEFAULT uuidv7()` |
| `user_id` | `uuid NOT NULL REFERENCES users(id) ON DELETE RESTRICT` |
| `role_id` | `uuid NOT NULL REFERENCES roles(id) ON DELETE RESTRICT` |
| `assigned_at` | `timestamptz NOT NULL DEFAULT now()` |
| `assigned_by` | `uuid REFERENCES users(id) ON DELETE RESTRICT` |
| `revoked_at` | `timestamptz` |
| `revoked_by` | `uuid REFERENCES users(id) ON DELETE RESTRICT` |

Table constraints:
- `CHECK (revoked_at IS NULL OR revoked_at >= assigned_at)`

## countries
| Column | SQL definition |
|---|---|
| `id` | `uuid PRIMARY KEY DEFAULT uuidv7()` |
| `iso2` | `char(2) NOT NULL UNIQUE CHECK (iso2 ~ '^[A-Z]{2}$')` |
| `iso3` | `char(3) NOT NULL UNIQUE CHECK (iso3 ~ '^[A-Z]{3}$')` |
| `name` | `varchar(150) NOT NULL` |
| `phone_code` | `varchar(10)` |
| `is_active` | `boolean NOT NULL DEFAULT true` |


## product_categories
| Column | SQL definition |
|---|---|
| `id` | `uuid PRIMARY KEY DEFAULT uuidv7()` |
| `code` | `varchar(30) NOT NULL UNIQUE` |
| `name` | `varchar(100) NOT NULL` |
| `description` | `text` |
| `parent_id` | `uuid REFERENCES product_categories(id) ON DELETE RESTRICT` |
| `sort_order` | `integer NOT NULL DEFAULT 0` |
| `is_active` | `boolean NOT NULL DEFAULT true` |

Table constraints:
- `CHECK (parent_id IS DISTINCT FROM id)`

## expense_categories
| Column | SQL definition |
|---|---|
| `id` | `uuid PRIMARY KEY DEFAULT uuidv7()` |
| `code` | `varchar(30) NOT NULL UNIQUE` |
| `name` | `varchar(100) NOT NULL` |
| `description` | `text` |
| `parent_id` | `uuid REFERENCES expense_categories(id) ON DELETE RESTRICT` |
| `sort_order` | `integer NOT NULL DEFAULT 0` |
| `is_active` | `boolean NOT NULL DEFAULT true` |

Table constraints:
- `CHECK (parent_id IS DISTINCT FROM id)`

## system_settings
| Column | SQL definition |
|---|---|
| `id` | `uuid PRIMARY KEY DEFAULT uuidv7()` |
| `key` | `varchar(100) NOT NULL UNIQUE` |
| `value` | `jsonb NOT NULL` |
| `value_type` | `text NOT NULL CHECK (value_type IN ('string','number','boolean','object','array'))` |
| `category` | `varchar(50) NOT NULL` |
| `description` | `text` |
| `validation_rules` | `jsonb` |
| `is_editable` | `boolean NOT NULL DEFAULT true` |
| `created_at` | `timestamptz NOT NULL DEFAULT now()` |
| `updated_at` | `timestamptz NOT NULL DEFAULT now()` |
| `version` | `integer NOT NULL DEFAULT 1 CHECK (version > 0)` |

Table constraints:
- `CHECK (jsonb_typeof(value)=value_type)`

## financial_rule_versions
| Column | SQL definition |
|---|---|
| `id` | `uuid PRIMARY KEY DEFAULT uuidv7()` |
| `code` | `varchar(50) NOT NULL` |
| `revision` | `integer NOT NULL CHECK (revision>0)` |
| `name` | `varchar(150) NOT NULL` |
| `description` | `text` |
| `parameters` | `jsonb NOT NULL CHECK (jsonb_typeof(parameters)='object')` |
| `calculation_version` | `varchar(50) NOT NULL` |
| `status` | `text NOT NULL CHECK (status IN ('draft','approved','retired'))` |
| `effective_from` | `timestamptz` |
| `effective_to` | `timestamptz` |
| `approved_by` | `uuid REFERENCES users(id) ON DELETE RESTRICT` |
| `approved_at` | `timestamptz` |
| `created_by` | `uuid REFERENCES users(id) ON DELETE RESTRICT` |
| `created_at` | `timestamptz NOT NULL DEFAULT now()` |

Table constraints:
- `UNIQUE (code,revision)`
- `CHECK (effective_to IS NULL OR effective_from IS NOT NULL AND effective_to > effective_from)`
- `CHECK (status='draft' OR (approved_by IS NOT NULL AND approved_at IS NOT NULL AND effective_from IS NOT NULL))`

## parties
| Column | SQL definition |
|---|---|
| `id` | `uuid PRIMARY KEY DEFAULT uuidv7()` |
| `user_id` | `uuid NOT NULL UNIQUE` |
| `user_account_type` | `text NOT NULL DEFAULT 'customer' CHECK (user_account_type='customer')` |
| `party_number` | `varchar(30) NOT NULL UNIQUE` |
| `first_name` | `varchar(100) NOT NULL` |
| `middle_name` | `varchar(100)` |
| `last_name` | `varchar(100)` |
| `display_name` | `varchar(200) NOT NULL` |
| `date_of_birth` | `date` |
| `nationality_id` | `uuid REFERENCES countries(id) ON DELETE RESTRICT` |
| `residence_country_id` | `uuid REFERENCES countries(id) ON DELETE RESTRICT` |
| `occupation` | `varchar(200)` |
| `source_of_funds` | `text` |
| `preferred_language` | `varchar(10) NOT NULL DEFAULT 'en'` |
| `preferred_timezone` | `varchar(100)` |
| `status` | `text NOT NULL CHECK (status IN ('active','suspended','closed'))` |
| `kyc_status` | `text NOT NULL CHECK (kyc_status IN ('not_submitted','pending','approved','rejected','expired'))` |
| `kyc_verified_at` | `timestamptz` |
| `created_at` | `timestamptz NOT NULL DEFAULT now()` |
| `updated_at` | `timestamptz NOT NULL DEFAULT now()` |
| `version` | `integer NOT NULL DEFAULT 1 CHECK (version > 0)` |

Table constraints:
- `FOREIGN KEY (user_id,user_account_type) REFERENCES users(id,account_type) ON DELETE RESTRICT`
- `CHECK (kyc_status <> 'approved' OR (date_of_birth IS NOT NULL AND nationality_id IS NOT NULL AND residence_country_id IS NOT NULL AND kyc_verified_at IS NOT NULL))`

## party_addresses
| Column | SQL definition |
|---|---|
| `id` | `uuid PRIMARY KEY DEFAULT uuidv7()` |
| `party_id` | `uuid NOT NULL REFERENCES parties(id) ON DELETE RESTRICT` |
| `address_type` | `text NOT NULL CHECK (address_type IN ('residential','business','mailing'))` |
| `address_line_1` | `varchar(250) NOT NULL` |
| `address_line_2` | `varchar(250)` |
| `city` | `varchar(100) NOT NULL` |
| `state_region` | `varchar(100)` |
| `postal_code` | `varchar(20)` |
| `country_id` | `uuid NOT NULL REFERENCES countries(id) ON DELETE RESTRICT` |
| `is_primary` | `boolean NOT NULL DEFAULT false` |
| `is_active` | `boolean NOT NULL DEFAULT true` |
| `created_at` | `timestamptz NOT NULL DEFAULT now()` |
| `updated_at` | `timestamptz NOT NULL DEFAULT now()` |
| `version` | `integer NOT NULL DEFAULT 1 CHECK (version > 0)` |


## party_contacts
| Column | SQL definition |
|---|---|
| `id` | `uuid PRIMARY KEY DEFAULT uuidv7()` |
| `party_id` | `uuid NOT NULL REFERENCES parties(id) ON DELETE RESTRICT` |
| `contact_type` | `text NOT NULL CHECK (contact_type IN ('mobile','telephone','email','whatsapp'))` |
| `value` | `varchar(254) NOT NULL` |
| `is_primary` | `boolean NOT NULL DEFAULT false` |
| `verified_at` | `timestamptz` |
| `is_active` | `boolean NOT NULL DEFAULT true` |
| `created_at` | `timestamptz NOT NULL DEFAULT now()` |
| `updated_at` | `timestamptz NOT NULL DEFAULT now()` |
| `version` | `integer NOT NULL DEFAULT 1 CHECK (version > 0)` |


## party_bank_accounts
| Column | SQL definition |
|---|---|
| `id` | `uuid PRIMARY KEY DEFAULT uuidv7()` |
| `party_id` | `uuid NOT NULL REFERENCES parties(id) ON DELETE RESTRICT` |
| `bank_name` | `varchar(200) NOT NULL` |
| `bank_country_id` | `uuid NOT NULL REFERENCES countries(id) ON DELETE RESTRICT` |
| `account_holder_name` | `varchar(200) NOT NULL` |
| `account_number_encrypted` | `bytea` |
| `iban_encrypted` | `bytea` |
| `account_last_four` | `varchar(4)` |
| `account_fingerprint` | `varchar(128) NOT NULL` |
| `encryption_key_id` | `text NOT NULL` |
| `swift_code` | `varchar(11)` |
| `currency_code` | `char(3) NOT NULL DEFAULT 'USD' CHECK (currency_code='USD')` |
| `verification_status` | `text NOT NULL CHECK (verification_status IN ('pending','verified','rejected'))` |
| `verified_by` | `uuid REFERENCES users(id) ON DELETE RESTRICT` |
| `verified_at` | `timestamptz` |
| `is_default` | `boolean NOT NULL DEFAULT false` |
| `is_active` | `boolean NOT NULL DEFAULT true` |
| `created_at` | `timestamptz NOT NULL DEFAULT now()` |
| `updated_at` | `timestamptz NOT NULL DEFAULT now()` |
| `version` | `integer NOT NULL DEFAULT 1 CHECK (version > 0)` |

Table constraints:
- `CHECK (account_number_encrypted IS NOT NULL OR iban_encrypted IS NOT NULL)`
- `CHECK (verification_status <> 'verified' OR (verified_by IS NOT NULL AND verified_at IS NOT NULL))`
- `UNIQUE (party_id,account_fingerprint)`

## party_roles
| Column | SQL definition |
|---|---|
| `id` | `uuid PRIMARY KEY DEFAULT uuidv7()` |
| `party_id` | `uuid NOT NULL REFERENCES parties(id) ON DELETE RESTRICT` |
| `role_code` | `text NOT NULL CHECK (role_code IN ('investor','manager','shareholder'))` |
| `status` | `text NOT NULL CHECK (status IN ('pending','active','suspended','revoked','rejected'))` |
| `approved_by` | `uuid REFERENCES users(id) ON DELETE RESTRICT` |
| `approved_at` | `timestamptz` |
| `suspended_at` | `timestamptz` |
| `revoked_at` | `timestamptz` |
| `reason` | `text` |
| `created_at` | `timestamptz NOT NULL DEFAULT now()` |
| `updated_at` | `timestamptz NOT NULL DEFAULT now()` |
| `version` | `integer NOT NULL DEFAULT 1 CHECK (version > 0)` |

Table constraints:
- `UNIQUE (party_id,role_code)`
- `CHECK (status <> 'active' OR (approved_by IS NOT NULL AND approved_at IS NOT NULL))`

## manager_profiles
| Column | SQL definition |
|---|---|
| `id` | `uuid PRIMARY KEY DEFAULT uuidv7()` |
| `party_id` | `uuid NOT NULL UNIQUE REFERENCES parties(id) ON DELETE RESTRICT` |
| `trading_name` | `varchar(200)` |
| `registration_number` | `varchar(100)` |
| `registration_country_id` | `uuid REFERENCES countries(id) ON DELETE RESTRICT` |
| `trading_activities` | `text` |
| `years_of_experience` | `integer CHECK (years_of_experience >= 0)` |
| `previous_shipment_count` | `integer CHECK (previous_shipment_count >= 0)` |
| `exposure_limit` | `bigint CHECK (exposure_limit >= 0)` |
| `trading_profile` | `text` |
| `approved_at` | `timestamptz` |
| `created_at` | `timestamptz NOT NULL DEFAULT now()` |
| `updated_at` | `timestamptz NOT NULL DEFAULT now()` |
| `version` | `integer NOT NULL DEFAULT 1 CHECK (version > 0)` |


## party_restrictions
| Column | SQL definition |
|---|---|
| `id` | `uuid PRIMARY KEY DEFAULT uuidv7()` |
| `party_id` | `uuid NOT NULL REFERENCES parties(id) ON DELETE RESTRICT` |
| `restriction_type` | `text NOT NULL CHECK (restriction_type IN ('investment_block','listing_block','withdrawal_block','deposit_block','wallet_hold','account_suspension'))` |
| `reason` | `text NOT NULL` |
| `effective_from` | `timestamptz NOT NULL` |
| `effective_to` | `timestamptz` |
| `imposed_by` | `uuid REFERENCES users(id) ON DELETE RESTRICT` |
| `released_by` | `uuid REFERENCES users(id) ON DELETE RESTRICT` |
| `released_at` | `timestamptz` |
| `release_reason` | `text` |
| `created_at` | `timestamptz NOT NULL DEFAULT now()` |

Table constraints:
- `CHECK (effective_to IS NULL OR effective_to > effective_from)`
- `CHECK (released_at IS NULL OR (released_by IS NOT NULL AND release_reason IS NOT NULL))`

## applications
| Column | SQL definition |
|---|---|
| `id` | `uuid PRIMARY KEY DEFAULT uuidv7()` |
| `application_number` | `varchar(30) NOT NULL UNIQUE` |
| `party_id` | `uuid NOT NULL REFERENCES parties(id) ON DELETE RESTRICT` |
| `application_type` | `text NOT NULL CHECK (application_type IN ('identity_kyc','investor_registration','manager_registration','kyc_renewal'))` |
| `status` | `text NOT NULL CHECK (status IN ('draft','submitted','under_review','approved','rejected','withdrawn'))` |
| `current_revision` | `integer NOT NULL DEFAULT 0 CHECK (current_revision >= 0)` |
| `submitted_at` | `timestamptz` |
| `approved_at` | `timestamptz` |
| `rejected_at` | `timestamptz` |
| `withdrawn_at` | `timestamptz` |
| `decision_reason` | `text` |
| `created_at` | `timestamptz NOT NULL DEFAULT now()` |
| `updated_at` | `timestamptz NOT NULL DEFAULT now()` |
| `version` | `integer NOT NULL DEFAULT 1 CHECK (version > 0)` |


## application_versions
| Column | SQL definition |
|---|---|
| `id` | `uuid PRIMARY KEY DEFAULT uuidv7()` |
| `application_id` | `uuid NOT NULL REFERENCES applications(id) ON DELETE RESTRICT` |
| `revision` | `integer NOT NULL CHECK (revision>0)` |
| `submitted_data_encrypted` | `bytea NOT NULL` |
| `encryption_key_id` | `text NOT NULL` |
| `submitted_by` | `uuid NOT NULL REFERENCES users(id) ON DELETE RESTRICT` |
| `submitted_at` | `timestamptz NOT NULL DEFAULT now()` |
| `content_hash` | `char(64) NOT NULL CHECK (content_hash ~ '^[0-9a-f]{64}$')` |

Table constraints:
- `UNIQUE (application_id,revision)`
- `UNIQUE (id,application_id)`

## compliance_checks
| Column | SQL definition |
|---|---|
| `id` | `uuid PRIMARY KEY DEFAULT uuidv7()` |
| `party_id` | `uuid NOT NULL REFERENCES parties(id) ON DELETE RESTRICT` |
| `application_version_id` | `uuid REFERENCES application_versions(id) ON DELETE RESTRICT` |
| `check_type` | `varchar(50) NOT NULL` |
| `provider_code` | `varchar(100)` |
| `external_reference` | `varchar(200)` |
| `status` | `text NOT NULL CHECK (status IN ('pending','running','completed','failed'))` |
| `result` | `text CHECK (result IN ('pass','fail','review'))` |
| `risk_level` | `text CHECK (risk_level IN ('low','medium','high'))` |
| `result_data_encrypted` | `bytea` |
| `encryption_key_id` | `text` |
| `reviewed_by` | `uuid REFERENCES users(id) ON DELETE RESTRICT` |
| `reviewed_at` | `timestamptz` |
| `expires_at` | `timestamptz` |
| `completed_at` | `timestamptz` |
| `notes` | `text` |
| `created_at` | `timestamptz NOT NULL DEFAULT now()` |
| `updated_at` | `timestamptz NOT NULL DEFAULT now()` |
| `version` | `integer NOT NULL DEFAULT 1 CHECK (version > 0)` |

Table constraints:
- `CHECK (result_data_encrypted IS NULL OR encryption_key_id IS NOT NULL)`

## country_restrictions
| Column | SQL definition |
|---|---|
| `id` | `uuid PRIMARY KEY DEFAULT uuidv7()` |
| `country_id` | `uuid NOT NULL REFERENCES countries(id) ON DELETE RESTRICT` |
| `restriction_type` | `text NOT NULL CHECK (restriction_type IN ('registration','investment','shipment_origin','shipment_destination','banking','all'))` |
| `reason` | `text NOT NULL` |
| `effective_from` | `timestamptz NOT NULL` |
| `effective_to` | `timestamptz` |
| `created_by` | `uuid REFERENCES users(id) ON DELETE RESTRICT` |
| `revoked_at` | `timestamptz` |
| `revoked_by` | `uuid REFERENCES users(id) ON DELETE RESTRICT` |
| `created_at` | `timestamptz NOT NULL DEFAULT now()` |

Table constraints:
- `CHECK (effective_to IS NULL OR effective_to > effective_from)`
- `CHECK (revoked_at IS NULL OR revoked_by IS NOT NULL)`
