BEGIN;
SET LOCAL search_path = public, pg_catalog;
CREATE TABLE parties (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  user_id uuid NOT NULL UNIQUE,
  user_account_type text NOT NULL DEFAULT 'customer' CHECK (user_account_type='customer'),
  party_number varchar(30) NOT NULL UNIQUE,
  first_name varchar(100) NOT NULL,
  middle_name varchar(100),
  last_name varchar(100),
  display_name varchar(200) NOT NULL,
  date_of_birth date,
  nationality_id uuid REFERENCES countries(id) ON DELETE RESTRICT,
  residence_country_id uuid REFERENCES countries(id) ON DELETE RESTRICT,
  occupation varchar(200),
  source_of_funds text,
  preferred_language varchar(10) NOT NULL DEFAULT 'en',
  preferred_timezone varchar(100),
  status text NOT NULL CHECK (status IN ('active','suspended','closed')),
  kyc_status text NOT NULL CHECK (kyc_status IN ('not_submitted','pending','approved','rejected','expired')),
  kyc_verified_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  version integer NOT NULL DEFAULT 1 CHECK (version > 0),
  FOREIGN KEY (user_id,user_account_type) REFERENCES users(id,account_type) ON DELETE RESTRICT,
  CHECK (kyc_status <> 'approved' OR (date_of_birth IS NOT NULL AND nationality_id IS NOT NULL AND residence_country_id IS NOT NULL AND kyc_verified_at IS NOT NULL))
);

CREATE TABLE party_addresses (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  party_id uuid NOT NULL REFERENCES parties(id) ON DELETE RESTRICT,
  address_type text NOT NULL CHECK (address_type IN ('residential','business','mailing')),
  address_line_1 varchar(250) NOT NULL,
  address_line_2 varchar(250),
  city varchar(100) NOT NULL,
  state_region varchar(100),
  postal_code varchar(20),
  country_id uuid NOT NULL REFERENCES countries(id) ON DELETE RESTRICT,
  is_primary boolean NOT NULL DEFAULT false,
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  version integer NOT NULL DEFAULT 1 CHECK (version > 0)
);

CREATE TABLE party_contacts (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  party_id uuid NOT NULL REFERENCES parties(id) ON DELETE RESTRICT,
  contact_type text NOT NULL CHECK (contact_type IN ('mobile','telephone','email','whatsapp')),
  value varchar(254) NOT NULL,
  is_primary boolean NOT NULL DEFAULT false,
  verified_at timestamptz,
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  version integer NOT NULL DEFAULT 1 CHECK (version > 0)
);

CREATE TABLE party_bank_accounts (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  party_id uuid NOT NULL REFERENCES parties(id) ON DELETE RESTRICT,
  bank_name varchar(200) NOT NULL,
  bank_country_id uuid NOT NULL REFERENCES countries(id) ON DELETE RESTRICT,
  account_holder_name varchar(200) NOT NULL,
  account_number_encrypted bytea,
  iban_encrypted bytea,
  account_last_four varchar(4),
  account_fingerprint varchar(128) NOT NULL,
  encryption_key_id text NOT NULL,
  swift_code varchar(11),
  currency_code char(3) NOT NULL DEFAULT 'USD' CHECK (currency_code='USD'),
  verification_status text NOT NULL CHECK (verification_status IN ('pending','verified','rejected')),
  verified_by uuid REFERENCES users(id) ON DELETE RESTRICT,
  verified_at timestamptz,
  is_default boolean NOT NULL DEFAULT false,
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  version integer NOT NULL DEFAULT 1 CHECK (version > 0),
  CHECK (account_number_encrypted IS NOT NULL OR iban_encrypted IS NOT NULL),
  CHECK (verification_status <> 'verified' OR (verified_by IS NOT NULL AND verified_at IS NOT NULL)),
  UNIQUE (party_id,account_fingerprint)
);

CREATE TABLE party_roles (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  party_id uuid NOT NULL REFERENCES parties(id) ON DELETE RESTRICT,
  role_code text NOT NULL CHECK (role_code IN ('investor','manager','shareholder')),
  status text NOT NULL CHECK (status IN ('pending','active','suspended','revoked','rejected')),
  approved_by uuid REFERENCES users(id) ON DELETE RESTRICT,
  approved_at timestamptz,
  suspended_at timestamptz,
  revoked_at timestamptz,
  reason text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  version integer NOT NULL DEFAULT 1 CHECK (version > 0),
  UNIQUE (party_id,role_code),
  CHECK (status <> 'active' OR (approved_by IS NOT NULL AND approved_at IS NOT NULL))
);

CREATE TABLE manager_profiles (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  party_id uuid NOT NULL UNIQUE REFERENCES parties(id) ON DELETE RESTRICT,
  trading_name varchar(200),
  registration_number varchar(100),
  registration_country_id uuid REFERENCES countries(id) ON DELETE RESTRICT,
  trading_activities text,
  years_of_experience integer CHECK (years_of_experience >= 0),
  previous_shipment_count integer CHECK (previous_shipment_count >= 0),
  exposure_limit bigint CHECK (exposure_limit >= 0),
  trading_profile text,
  approved_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  version integer NOT NULL DEFAULT 1 CHECK (version > 0)
);

CREATE TABLE party_restrictions (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  party_id uuid NOT NULL REFERENCES parties(id) ON DELETE RESTRICT,
  restriction_type text NOT NULL CHECK (restriction_type IN ('investment_block','listing_block','withdrawal_block','deposit_block','wallet_hold','account_suspension')),
  reason text NOT NULL,
  effective_from timestamptz NOT NULL,
  effective_to timestamptz,
  imposed_by uuid REFERENCES users(id) ON DELETE RESTRICT,
  released_by uuid REFERENCES users(id) ON DELETE RESTRICT,
  released_at timestamptz,
  release_reason text,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (effective_to IS NULL OR effective_to > effective_from),
  CHECK (released_at IS NULL OR (released_by IS NOT NULL AND release_reason IS NOT NULL))
);

CREATE TABLE applications (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  application_number varchar(30) NOT NULL UNIQUE,
  party_id uuid NOT NULL REFERENCES parties(id) ON DELETE RESTRICT,
  application_type text NOT NULL CHECK (application_type IN ('identity_kyc','investor_registration','manager_registration','kyc_renewal')),
  status text NOT NULL CHECK (status IN ('draft','submitted','under_review','approved','rejected','withdrawn')),
  current_revision integer NOT NULL DEFAULT 0 CHECK (current_revision >= 0),
  submitted_at timestamptz,
  approved_at timestamptz,
  rejected_at timestamptz,
  withdrawn_at timestamptz,
  decision_reason text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  version integer NOT NULL DEFAULT 1 CHECK (version > 0)
);

CREATE TABLE application_versions (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  application_id uuid NOT NULL REFERENCES applications(id) ON DELETE RESTRICT,
  revision integer NOT NULL CHECK (revision>0),
  submitted_data_encrypted bytea NOT NULL,
  encryption_key_id text NOT NULL,
  submitted_by uuid NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
  submitted_at timestamptz NOT NULL DEFAULT now(),
  content_hash char(64) NOT NULL CHECK (content_hash ~ '^[0-9a-f]{64}$'),
  UNIQUE (application_id,revision),
  UNIQUE (id,application_id)
);

CREATE TABLE compliance_checks (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  party_id uuid NOT NULL REFERENCES parties(id) ON DELETE RESTRICT,
  application_version_id uuid REFERENCES application_versions(id) ON DELETE RESTRICT,
  check_type varchar(50) NOT NULL,
  provider_code varchar(100),
  external_reference varchar(200),
  status text NOT NULL CHECK (status IN ('pending','running','completed','failed')),
  result text CHECK (result IN ('pass','fail','review')),
  risk_level text CHECK (risk_level IN ('low','medium','high')),
  result_data_encrypted bytea,
  encryption_key_id text,
  reviewed_by uuid REFERENCES users(id) ON DELETE RESTRICT,
  reviewed_at timestamptz,
  expires_at timestamptz,
  completed_at timestamptz,
  notes text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  version integer NOT NULL DEFAULT 1 CHECK (version > 0),
  CHECK (result_data_encrypted IS NULL OR encryption_key_id IS NOT NULL)
);

CREATE TABLE country_restrictions (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  country_id uuid NOT NULL REFERENCES countries(id) ON DELETE RESTRICT,
  restriction_type text NOT NULL CHECK (restriction_type IN ('registration','investment','shipment_origin','shipment_destination','banking','all')),
  reason text NOT NULL,
  effective_from timestamptz NOT NULL,
  effective_to timestamptz,
  created_by uuid REFERENCES users(id) ON DELETE RESTRICT,
  revoked_at timestamptz,
  revoked_by uuid REFERENCES users(id) ON DELETE RESTRICT,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (effective_to IS NULL OR effective_to > effective_from),
  CHECK (revoked_at IS NULL OR revoked_by IS NOT NULL)
);

CREATE UNIQUE INDEX uq_primary_address ON party_addresses(party_id,address_type) WHERE is_primary AND is_active;
CREATE UNIQUE INDEX uq_primary_contact ON party_contacts(party_id,contact_type) WHERE is_primary AND is_active;
CREATE UNIQUE INDEX uq_default_bank ON party_bank_accounts(party_id) WHERE is_default AND is_active;
CREATE UNIQUE INDEX uq_open_application ON applications(party_id,application_type) WHERE status IN ('draft','submitted','under_review');
CREATE INDEX ix_parties_status ON parties(kyc_status,status);
CREATE INDEX ix_parties_residence ON parties(residence_country_id);
CREATE INDEX ix_party_roles_status ON party_roles(role_code,status);
CREATE INDEX ix_addresses_party ON party_addresses(party_id);
CREATE INDEX ix_contacts_party ON party_contacts(party_id);
CREATE INDEX ix_banks_party_status ON party_bank_accounts(party_id,verification_status);
CREATE INDEX ix_party_restrictions_lookup ON party_restrictions(party_id,restriction_type,effective_from);
CREATE INDEX ix_applications_queue ON applications(status,application_type,submitted_at);
CREATE INDEX ix_applications_party ON applications(party_id,application_type);
CREATE INDEX ix_compliance_party ON compliance_checks(party_id,check_type);
CREATE INDEX ix_compliance_expiry ON compliance_checks(status,expires_at);
CREATE INDEX ix_compliance_version ON compliance_checks(application_version_id);
CREATE INDEX ix_country_restrictions ON country_restrictions(country_id,restriction_type,effective_from);
CREATE FUNCTION reject_application_snapshot_change() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN RAISE EXCEPTION 'application snapshot is immutable'; END $$;
CREATE TRIGGER immutable_application_versions BEFORE UPDATE OR DELETE ON application_versions FOR EACH ROW EXECUTE FUNCTION reject_application_snapshot_change();
COMMIT;
