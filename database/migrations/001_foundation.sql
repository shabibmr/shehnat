BEGIN;
SET LOCAL search_path = public, pg_catalog;
CREATE TABLE users (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  email varchar(254) NOT NULL CHECK (email = lower(btrim(email)) AND length(email)>0),
  password_hash text NOT NULL CHECK (length(password_hash)>0),
  account_type text NOT NULL CHECK (account_type IN ('customer','staff')),
  status text NOT NULL CHECK (status IN ('pending_verification','active','suspended','disabled')),
  email_verified_at timestamptz,
  failed_login_count integer NOT NULL DEFAULT 0 CHECK (failed_login_count >= 0),
  locked_until timestamptz,
  last_login_at timestamptz,
  password_changed_at timestamptz,
  token_version integer NOT NULL DEFAULT 1 CHECK (token_version > 0),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  version integer NOT NULL DEFAULT 1 CHECK (version > 0),
  UNIQUE (email),
  UNIQUE (id,account_type)
);

CREATE TABLE roles (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  code varchar(50) NOT NULL UNIQUE,
  name varchar(100) NOT NULL,
  description text,
  is_system boolean NOT NULL DEFAULT false,
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE permissions (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  code varchar(100) NOT NULL UNIQUE,
  name varchar(150) NOT NULL,
  module varchar(50) NOT NULL,
  description text,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE role_permissions (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  role_id uuid NOT NULL REFERENCES roles(id) ON DELETE RESTRICT,
  permission_id uuid NOT NULL REFERENCES permissions(id) ON DELETE RESTRICT,
  assigned_at timestamptz NOT NULL DEFAULT now(),
  assigned_by uuid REFERENCES users(id) ON DELETE RESTRICT,
  UNIQUE (role_id,permission_id)
);

CREATE TABLE user_roles (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  user_id uuid NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
  role_id uuid NOT NULL REFERENCES roles(id) ON DELETE RESTRICT,
  assigned_at timestamptz NOT NULL DEFAULT now(),
  assigned_by uuid REFERENCES users(id) ON DELETE RESTRICT,
  revoked_at timestamptz,
  revoked_by uuid REFERENCES users(id) ON DELETE RESTRICT,
  CHECK (revoked_at IS NULL OR revoked_at >= assigned_at)
);

CREATE TABLE countries (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  iso2 char(2) NOT NULL UNIQUE CHECK (iso2 ~ '^[A-Z]{2}$'),
  iso3 char(3) NOT NULL UNIQUE CHECK (iso3 ~ '^[A-Z]{3}$'),
  name varchar(150) NOT NULL,
  phone_code varchar(10),
  is_active boolean NOT NULL DEFAULT true
);

CREATE TABLE product_categories (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  code varchar(30) NOT NULL UNIQUE,
  name varchar(100) NOT NULL,
  description text,
  parent_id uuid REFERENCES product_categories(id) ON DELETE RESTRICT,
  sort_order integer NOT NULL DEFAULT 0,
  is_active boolean NOT NULL DEFAULT true,
  CHECK (parent_id IS DISTINCT FROM id)
);

CREATE TABLE expense_categories (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  code varchar(30) NOT NULL UNIQUE,
  name varchar(100) NOT NULL,
  description text,
  parent_id uuid REFERENCES expense_categories(id) ON DELETE RESTRICT,
  sort_order integer NOT NULL DEFAULT 0,
  is_active boolean NOT NULL DEFAULT true,
  CHECK (parent_id IS DISTINCT FROM id)
);

CREATE TABLE system_settings (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  key varchar(100) NOT NULL UNIQUE,
  value jsonb NOT NULL,
  value_type text NOT NULL CHECK (value_type IN ('string','number','boolean','object','array')),
  category varchar(50) NOT NULL,
  description text,
  validation_rules jsonb,
  is_editable boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  version integer NOT NULL DEFAULT 1 CHECK (version > 0),
  CHECK (jsonb_typeof(value)=value_type)
);

CREATE TABLE financial_rule_versions (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  code varchar(50) NOT NULL,
  revision integer NOT NULL CHECK (revision>0),
  name varchar(150) NOT NULL,
  description text,
  parameters jsonb NOT NULL CHECK (jsonb_typeof(parameters)='object'),
  calculation_version varchar(50) NOT NULL,
  status text NOT NULL CHECK (status IN ('draft','approved','retired')),
  effective_from timestamptz,
  effective_to timestamptz,
  approved_by uuid REFERENCES users(id) ON DELETE RESTRICT,
  approved_at timestamptz,
  created_by uuid REFERENCES users(id) ON DELETE RESTRICT,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (code,revision),
  CHECK (effective_to IS NULL OR effective_from IS NOT NULL AND effective_to > effective_from),
  CHECK (status='draft' OR (approved_by IS NOT NULL AND approved_at IS NOT NULL AND effective_from IS NOT NULL))
);

CREATE UNIQUE INDEX uq_user_roles_active ON user_roles(user_id,role_id) WHERE revoked_at IS NULL;
CREATE INDEX ix_user_roles_role ON user_roles(role_id);
CREATE INDEX ix_role_permissions_permission ON role_permissions(permission_id);
CREATE INDEX ix_users_status ON users(status);
CREATE INDEX ix_financial_rules_effective ON financial_rule_versions(code,status,effective_from);
CREATE FUNCTION reject_approved_rule_change() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF OLD.status IN ('approved','retired') THEN
   IF TG_OP = 'DELETE' THEN RAISE EXCEPTION 'approved financial rule is immutable'; END IF;
   IF OLD.status='approved' AND NEW.status='retired' AND (to_jsonb(NEW)-'status'-'effective_to')=(to_jsonb(OLD)-'status'-'effective_to') THEN RETURN NEW; END IF;
   RAISE EXCEPTION 'approved financial rule is immutable';
 END IF;
 IF TG_OP='DELETE' THEN RETURN OLD; END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER immutable_financial_rules BEFORE UPDATE OR DELETE ON financial_rule_versions FOR EACH ROW EXECUTE FUNCTION reject_approved_rule_change();
COMMIT;
