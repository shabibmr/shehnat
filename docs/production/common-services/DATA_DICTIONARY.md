# Common services data dictionary — 16 tables
Canonical definitions in database/migrations/003_common_services.sql. Fields without NOT NULL are nullable unless PK. UUIDv7 defaults; timestamps UTC.

## approval_workflows
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
code text NOT NULL,
revision integer NOT NULL CHECK (revision>0),
name text NOT NULL,
subject_type text NOT NULL CHECK (subject_type IN ('identity_kyc','investor_registration','manager_registration','kyc_renewal')),
status text NOT NULL DEFAULT 'draft' CHECK (status IN ('draft','published','retired')),
created_by uuid REFERENCES users(id),
created_at timestamptz NOT NULL DEFAULT now(),
published_at timestamptz,
UNIQUE(code,revision),
UNIQUE(id,subject_type),
CHECK (status='draft' OR published_at IS NOT NULL)
```

## approval_workflow_steps
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
workflow_id uuid NOT NULL REFERENCES approval_workflows(id),
sequence_no integer NOT NULL CHECK (sequence_no>0),
name text NOT NULL,
required_role_id uuid NOT NULL REFERENCES roles(id),
required_permission_id uuid NOT NULL REFERENCES permissions(id),
required_approvals integer NOT NULL DEFAULT 1 CHECK (required_approvals BETWEEN 1 AND 20),
maker_checker boolean NOT NULL DEFAULT true,
allow_owner_override boolean NOT NULL DEFAULT true,
UNIQUE(workflow_id,sequence_no),
UNIQUE(id,workflow_id)
```

## approval_subjects
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
subject_type text NOT NULL CHECK (subject_type IN ('identity_kyc','investor_registration','manager_registration','kyc_renewal')),
application_version_id uuid NOT NULL UNIQUE REFERENCES application_versions(id),
created_at timestamptz NOT NULL DEFAULT now(),
UNIQUE(id,subject_type)
```

## approval_requests
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
subject_id uuid NOT NULL,
subject_type text NOT NULL,
workflow_id uuid NOT NULL,
requested_by uuid NOT NULL REFERENCES users(id),
assigned_to uuid REFERENCES users(id),
status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','approved','rejected','returned','cancelled')),
current_step_id uuid NOT NULL,
requested_at timestamptz NOT NULL DEFAULT now(),
decided_at timestamptz,
version integer NOT NULL DEFAULT 1 CHECK (version>0),
FOREIGN KEY(subject_id,subject_type) REFERENCES approval_subjects(id,subject_type),
FOREIGN KEY(workflow_id,subject_type) REFERENCES approval_workflows(id,subject_type),
FOREIGN KEY(current_step_id,workflow_id) REFERENCES approval_workflow_steps(id,workflow_id),
UNIQUE(id,workflow_id),
CHECK ((status='pending')=(decided_at IS NULL))
```

## approval_actions
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
request_id uuid NOT NULL,
workflow_id uuid NOT NULL,
step_id uuid NOT NULL,
actor_id uuid NOT NULL REFERENCES users(id),
action text NOT NULL CHECK (action IN ('approve','reject','return','assign','unassign','cancel')),
assignee_id uuid REFERENCES users(id),
reason text,
created_at timestamptz NOT NULL DEFAULT now(),
FOREIGN KEY(request_id,workflow_id) REFERENCES approval_requests(id,workflow_id),
FOREIGN KEY(step_id,workflow_id) REFERENCES approval_workflow_steps(id,workflow_id),
CHECK ((action='assign')=(assignee_id IS NOT NULL)),
CHECK (action NOT IN ('reject','return','cancel') OR length(btrim(coalesce(reason,'')))>0)
```

## documents
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
owner_party_id uuid NOT NULL REFERENCES parties(id),
document_type text NOT NULL CHECK (length(btrim(document_type))>0),
status text NOT NULL DEFAULT 'active' CHECK (status IN ('active','archived')),
created_by uuid NOT NULL REFERENCES users(id),
created_at timestamptz NOT NULL DEFAULT now()
```

## document_versions
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
document_id uuid NOT NULL REFERENCES documents(id),
revision integer NOT NULL CHECK (revision>0),
original_filename text NOT NULL,
mime_type text NOT NULL CHECK (mime_type IN ('application/pdf','image/jpeg','image/png')),
size_bytes bigint NOT NULL CHECK (size_bytes BETWEEN 1 AND 5242880),
sha256 char(64) NOT NULL CHECK (sha256 ~ '^[0-9a-f]{64}$'),
storage_key text NOT NULL UNIQUE,
encryption_key_id text NOT NULL,
scan_status text NOT NULL CHECK (scan_status IN ('pending','clean','rejected')),
uploaded_by uuid NOT NULL REFERENCES users(id),
created_at timestamptz NOT NULL DEFAULT now(),
UNIQUE(document_id,revision)
```

## document_links
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
document_version_id uuid NOT NULL REFERENCES document_versions(id),
application_version_id uuid NOT NULL REFERENCES application_versions(id),
purpose text NOT NULL CHECK (length(btrim(purpose))>0),
linked_by uuid NOT NULL REFERENCES users(id),
created_at timestamptz NOT NULL DEFAULT now(),
UNIQUE(application_version_id,purpose,document_version_id)
```

## document_access_logs
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
document_version_id uuid NOT NULL REFERENCES document_versions(id),
actor_id uuid NOT NULL REFERENCES users(id),
action text NOT NULL CHECK (action IN ('view','download','denied')),
request_id text NOT NULL,
created_at timestamptz NOT NULL DEFAULT now()
```

## audit_logs
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
actor_id uuid REFERENCES users(id),
actor_kind text NOT NULL CHECK (actor_kind IN ('user','system')),
action text NOT NULL,
entity_type text NOT NULL,
entity_id uuid,
request_id text,
details jsonb NOT NULL DEFAULT '{}' CHECK (jsonb_typeof(details)='object'),
created_at timestamptz NOT NULL DEFAULT now(),
CHECK ((actor_kind='user')=(actor_id IS NOT NULL))
```

## notifications
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
recipient_user_id uuid NOT NULL REFERENCES users(id),
channel text NOT NULL CHECK (channel IN ('in_app','email','sms','push')),
template_code text NOT NULL,
payload jsonb NOT NULL DEFAULT '{}' CHECK (jsonb_typeof(payload)='object'),
dedupe_key text NOT NULL UNIQUE,
status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','processing','delivered','failed','dead')),
attempt_count integer NOT NULL DEFAULT 0 CHECK (attempt_count>=0),
available_at timestamptz NOT NULL DEFAULT now(),
lease_until timestamptz,
lease_token uuid,
provider_reference text,
last_error_code text,
delivered_at timestamptz,
read_at timestamptz,
created_at timestamptz NOT NULL DEFAULT now(),
CHECK ((status='processing')=(lease_until IS NOT NULL AND lease_token IS NOT NULL)),
CHECK (status='processing' OR (lease_until IS NULL AND lease_token IS NULL)),
CHECK ((status='delivered')=(delivered_at IS NOT NULL)),
CHECK (read_at IS NULL OR (channel='in_app' AND status='delivered'))
```

## comments
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
application_id uuid REFERENCES applications(id),
approval_request_id uuid REFERENCES approval_requests(id),
author_id uuid NOT NULL REFERENCES users(id),
visibility text NOT NULL CHECK (visibility IN ('internal','participant')),
body text NOT NULL CHECK (length(btrim(body)) BETWEEN 1 AND 4000),
created_at timestamptz NOT NULL DEFAULT now(),
CHECK (num_nonnulls(application_id,approval_request_id)=1)
```

## legal_documents
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
code text NOT NULL,
locale text NOT NULL,
revision integer NOT NULL CHECK (revision>0),
title text NOT NULL,
body text NOT NULL,
content_hash char(64) NOT NULL CHECK (content_hash ~ '^[0-9a-f]{64}$'),
status text NOT NULL DEFAULT 'draft' CHECK (status IN ('draft','published','retired')),
effective_from timestamptz,
retired_at timestamptz,
created_by uuid NOT NULL REFERENCES users(id),
published_by uuid REFERENCES users(id),
created_at timestamptz NOT NULL DEFAULT now(),
UNIQUE(code,locale,revision),
CHECK (status='draft' OR (effective_from IS NOT NULL AND published_by IS NOT NULL)),
CHECK ((status='retired')=(retired_at IS NOT NULL)),
CHECK (retired_at IS NULL OR retired_at>effective_from)
```

## user_consents
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
user_id uuid NOT NULL REFERENCES users(id),
legal_document_id uuid NOT NULL REFERENCES legal_documents(id),
accepted_at timestamptz NOT NULL DEFAULT now(),
request_id text NOT NULL,
UNIQUE(user_id,legal_document_id)
```

## idempotency_keys
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
actor_id uuid NOT NULL REFERENCES users(id),
operation text NOT NULL,
key text NOT NULL CHECK (length(key) BETWEEN 1 AND 200),
request_hash char(64) NOT NULL CHECK (request_hash ~ '^[0-9a-f]{64}$'),
status text NOT NULL DEFAULT 'processing' CHECK (status IN ('processing','completed')),
response_status integer CHECK (response_status BETWEEN 100 AND 599),
response_body jsonb,
created_at timestamptz NOT NULL DEFAULT now(),
completed_at timestamptz,
UNIQUE(actor_id,operation,key),
CHECK ((status='completed')=(completed_at IS NOT NULL AND response_status IS NOT NULL)),
CHECK (status='completed' OR response_body IS NULL)
```

## outbox_events
```sql
id uuid PRIMARY KEY DEFAULT uuidv7(),
event_type text NOT NULL,
aggregate_type text NOT NULL,
aggregate_id uuid NOT NULL,
dedupe_key text NOT NULL UNIQUE,
payload jsonb NOT NULL DEFAULT '{}' CHECK (jsonb_typeof(payload)='object'),
status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','processing','published','failed','dead')),
attempt_count integer NOT NULL DEFAULT 0 CHECK (attempt_count>=0),
available_at timestamptz NOT NULL DEFAULT now(),
lease_until timestamptz,
lease_token uuid,
last_error_code text,
published_at timestamptz,
created_at timestamptz NOT NULL DEFAULT now(),
CHECK ((status='processing')=(lease_until IS NOT NULL AND lease_token IS NOT NULL)),
CHECK (status='processing' OR (lease_until IS NULL AND lease_token IS NULL)),
CHECK ((status='published')=(published_at IS NOT NULL))
```
