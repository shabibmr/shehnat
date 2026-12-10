BEGIN;
SET LOCAL search_path=public,pg_catalog;
CREATE TABLE approval_workflows (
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
);

CREATE TABLE approval_workflow_steps (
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
);

CREATE TABLE approval_subjects (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  subject_type text NOT NULL CHECK (subject_type IN ('identity_kyc','investor_registration','manager_registration','kyc_renewal')),
  application_version_id uuid NOT NULL UNIQUE REFERENCES application_versions(id),
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE(id,subject_type)
);

CREATE TABLE approval_requests (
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
);

CREATE TABLE approval_actions (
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
);

CREATE TABLE documents (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  owner_party_id uuid NOT NULL REFERENCES parties(id),
  document_type text NOT NULL CHECK (length(btrim(document_type))>0),
  status text NOT NULL DEFAULT 'active' CHECK (status IN ('active','archived')),
  created_by uuid NOT NULL REFERENCES users(id),
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE document_versions (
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
);

CREATE TABLE document_links (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  document_version_id uuid NOT NULL REFERENCES document_versions(id),
  application_version_id uuid NOT NULL REFERENCES application_versions(id),
  purpose text NOT NULL CHECK (length(btrim(purpose))>0),
  linked_by uuid NOT NULL REFERENCES users(id),
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE(application_version_id,purpose,document_version_id)
);

CREATE TABLE document_access_logs (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  document_version_id uuid NOT NULL REFERENCES document_versions(id),
  actor_id uuid NOT NULL REFERENCES users(id),
  action text NOT NULL CHECK (action IN ('view','download','denied')),
  request_id text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE audit_logs (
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
);

CREATE TABLE notifications (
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
);

CREATE TABLE comments (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  application_id uuid REFERENCES applications(id),
  approval_request_id uuid REFERENCES approval_requests(id),
  author_id uuid NOT NULL REFERENCES users(id),
  visibility text NOT NULL CHECK (visibility IN ('internal','participant')),
  body text NOT NULL CHECK (length(btrim(body)) BETWEEN 1 AND 4000),
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (num_nonnulls(application_id,approval_request_id)=1)
);

CREATE TABLE legal_documents (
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
);

CREATE TABLE user_consents (
  id uuid PRIMARY KEY DEFAULT uuidv7(),
  user_id uuid NOT NULL REFERENCES users(id),
  legal_document_id uuid NOT NULL REFERENCES legal_documents(id),
  accepted_at timestamptz NOT NULL DEFAULT now(),
  request_id text NOT NULL,
  UNIQUE(user_id,legal_document_id)
);

CREATE TABLE idempotency_keys (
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
);

CREATE TABLE outbox_events (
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
);
CREATE UNIQUE INDEX uq_approval_workflow_published ON approval_workflows(code) WHERE status='published';
CREATE UNIQUE INDEX uq_approval_subject_request ON approval_requests(subject_id);
CREATE UNIQUE INDEX uq_approval_vote ON approval_actions(request_id,step_id,actor_id) WHERE action='approve';
CREATE INDEX ix_approval_queue ON approval_requests(status,assigned_to,requested_at);
CREATE INDEX ix_approval_actions_request ON approval_actions(request_id,created_at);
CREATE INDEX ix_approval_steps_role ON approval_workflow_steps(required_role_id);
CREATE INDEX ix_documents_owner ON documents(owner_party_id,status);
CREATE INDEX ix_document_links_application ON document_links(application_version_id);
CREATE INDEX ix_document_access_version ON document_access_logs(document_version_id,created_at);
CREATE INDEX ix_audit_entity ON audit_logs(entity_type,entity_id,created_at);
CREATE INDEX ix_audit_actor ON audit_logs(actor_id,created_at);
CREATE INDEX ix_notifications_queue ON notifications(status,available_at);
CREATE INDEX ix_notifications_inbox ON notifications(recipient_user_id,created_at DESC);
CREATE INDEX ix_comments_application ON comments(application_id,created_at);
CREATE INDEX ix_comments_approval ON comments(approval_request_id,created_at);
CREATE UNIQUE INDEX uq_legal_published ON legal_documents(code,locale) WHERE status='published';
CREATE INDEX ix_consents_document ON user_consents(legal_document_id);
CREATE INDEX ix_outbox_queue ON outbox_events(status,available_at);
CREATE INDEX ix_outbox_aggregate ON outbox_events(aggregate_type,aggregate_id,created_at);

-- Append-only history. Administrative owners can still disable triggers; protect DB roles.
CREATE FUNCTION common_reject_mutation() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN RAISE EXCEPTION 'immutable history: %', TG_TABLE_NAME; END $$;

CREATE FUNCTION common_guard_workflow() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF TG_OP='DELETE' THEN
   IF OLD.status<>'draft' THEN RAISE EXCEPTION 'published workflow is immutable'; END IF;
   RETURN OLD;
 END IF;
 IF TG_OP='INSERT' THEN
   IF NEW.status<>'draft' THEN RAISE EXCEPTION 'create draft first'; END IF;
   RETURN NEW;
 END IF;
 IF OLD.status='draft' THEN
   IF NEW.status='retired' THEN RAISE EXCEPTION 'publish before retirement'; END IF;
   IF NEW.status='published' AND NOT EXISTS(SELECT 1 FROM approval_workflow_steps WHERE workflow_id=OLD.id) THEN RAISE EXCEPTION 'workflow has no steps'; END IF;
   RETURN NEW;
 END IF;
 IF OLD.status='published' AND NEW.status='retired' AND (to_jsonb(OLD)-'status')=(to_jsonb(NEW)-'status') THEN RETURN NEW; END IF;
 RAISE EXCEPTION 'published workflow is immutable';
END $$;
CREATE TRIGGER guard_workflow BEFORE INSERT OR UPDATE OR DELETE ON approval_workflows FOR EACH ROW EXECUTE FUNCTION common_guard_workflow();

CREATE FUNCTION common_guard_workflow_step() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE w uuid; st text;
BEGIN
 IF TG_OP='UPDATE' AND OLD.workflow_id<>NEW.workflow_id THEN RAISE EXCEPTION 'step cannot move workflows'; END IF;
 IF TG_OP='DELETE' THEN w:=OLD.workflow_id; ELSE w:=NEW.workflow_id; END IF;
 SELECT status INTO st FROM approval_workflows WHERE id=w FOR UPDATE;
 IF st IS DISTINCT FROM 'draft' THEN RAISE EXCEPTION 'workflow steps are immutable after publication'; END IF;
 IF TG_OP='DELETE' THEN RETURN OLD; END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER guard_workflow_step BEFORE INSERT OR UPDATE OR DELETE ON approval_workflow_steps FOR EACH ROW EXECUTE FUNCTION common_guard_workflow_step();

CREATE FUNCTION common_guard_subject() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE t text;
BEGIN
 SELECT a.application_type INTO t FROM applications a JOIN application_versions v ON v.application_id=a.id WHERE v.id=NEW.application_version_id;
 IF t IS DISTINCT FROM NEW.subject_type THEN RAISE EXCEPTION 'subject type mismatch'; END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER guard_subject BEFORE INSERT ON approval_subjects FOR EACH ROW EXECUTE FUNCTION common_guard_subject();

CREATE FUNCTION common_is_owner(actor uuid) RETURNS boolean LANGUAGE sql STABLE AS $$
 SELECT EXISTS(SELECT 1 FROM users u JOIN user_roles ur ON ur.user_id=u.id JOIN roles r ON r.id=ur.role_id
 WHERE u.id=actor AND u.account_type='staff' AND u.status='active' AND ur.revoked_at IS NULL AND r.is_active AND r.code='owner')
$$;
CREATE FUNCTION common_can_review(actor uuid, step uuid) RETURNS boolean LANGUAGE sql STABLE AS $$
 SELECT EXISTS(SELECT 1 FROM approval_workflow_steps s JOIN users u ON u.id=actor
 JOIN user_roles ur ON ur.user_id=u.id JOIN roles r ON r.id=ur.role_id
 JOIN role_permissions rp ON rp.role_id=r.id
 WHERE s.id=step AND u.status='active' AND u.account_type='staff' AND ur.revoked_at IS NULL AND r.is_active
 AND rp.permission_id=s.required_permission_id AND (r.id=s.required_role_id OR (s.allow_owner_override AND r.code='owner')))
$$;

CREATE FUNCTION common_guard_request_insert() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE w approval_workflows%ROWTYPE; a applications%ROWTYPE; v application_versions%ROWTYPE; first_step uuid;
BEGIN
 SELECT * INTO w FROM approval_workflows WHERE id=NEW.workflow_id FOR SHARE;
 IF w.status IS DISTINCT FROM 'published' THEN RAISE EXCEPTION 'workflow not published'; END IF;
 SELECT av.* INTO v FROM approval_subjects s JOIN application_versions av ON av.id=s.application_version_id WHERE s.id=NEW.subject_id;
 SELECT * INTO a FROM applications WHERE id=v.application_id FOR UPDATE;
 IF a.status NOT IN ('submitted','under_review') OR a.current_revision<>v.revision THEN RAISE EXCEPTION 'stale or unsubmitted application'; END IF;
 IF NOT EXISTS(SELECT 1 FROM parties p JOIN users u ON u.id=p.user_id WHERE p.id=a.party_id AND u.id=NEW.requested_by AND u.status='active') THEN RAISE EXCEPTION 'requester must be active applicant'; END IF;
 SELECT id INTO first_step FROM approval_workflow_steps WHERE workflow_id=w.id ORDER BY sequence_no LIMIT 1;
 IF NEW.status<>'pending' OR NEW.current_step_id IS DISTINCT FROM first_step OR NEW.assigned_to IS NOT NULL THEN RAISE EXCEPTION 'invalid initial request'; END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER guard_request_insert BEFORE INSERT ON approval_requests FOR EACH ROW EXECUTE FUNCTION common_guard_request_insert();

-- All request state changes come from this trigger. Runtime roles must not have direct UPDATE/DELETE on requests.
CREATE FUNCTION common_apply_approval_action() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE r approval_requests%ROWTYPE; s approval_workflow_steps%ROWTYPE; v application_versions%ROWTYPE; a applications%ROWTYPE; next_step uuid; votes integer; owner_actor boolean;
BEGIN
 SELECT * INTO r FROM approval_requests WHERE id=NEW.request_id FOR UPDATE;
 IF r.status IS DISTINCT FROM 'pending' OR r.current_step_id IS DISTINCT FROM NEW.step_id OR r.workflow_id IS DISTINCT FROM NEW.workflow_id THEN RAISE EXCEPTION 'stale approval action'; END IF;
 SELECT * INTO s FROM approval_workflow_steps WHERE id=r.current_step_id;
 SELECT av.* INTO v FROM approval_subjects sub JOIN application_versions av ON av.id=sub.application_version_id WHERE sub.id=r.subject_id;
 SELECT * INTO a FROM applications WHERE id=v.application_id FOR UPDATE;
 IF a.current_revision<>v.revision OR a.status NOT IN ('submitted','under_review') THEN RAISE EXCEPTION 'stale application revision'; END IF;
 owner_actor:=common_is_owner(NEW.actor_id);
 IF NOT common_can_review(NEW.actor_id,s.id) THEN RAISE EXCEPTION 'actor not authorised for step'; END IF;
 IF s.maker_checker AND NEW.actor_id IN (r.requested_by,v.submitted_by) THEN RAISE EXCEPTION 'maker cannot decide own request'; END IF;
 IF NEW.action IN ('assign','unassign') THEN
   IF r.assigned_to IS NOT NULL AND r.assigned_to<>NEW.actor_id AND NOT owner_actor THEN RAISE EXCEPTION 'assignment belongs to another reviewer'; END IF;
   IF NEW.action='assign' AND NOT common_can_review(NEW.assignee_id,s.id) THEN RAISE EXCEPTION 'assignee not eligible'; END IF;
   UPDATE approval_requests SET assigned_to=NEW.assignee_id,version=version+1 WHERE id=r.id;
 ELSIF NEW.action='cancel' THEN
   IF NOT owner_actor THEN RAISE EXCEPTION 'only owner cancels approval request'; END IF;
   UPDATE approval_requests SET status='cancelled',decided_at=now(),version=version+1 WHERE id=r.id;
 ELSE
   IF r.assigned_to IS NOT NULL AND r.assigned_to<>NEW.actor_id AND NOT (owner_actor AND s.allow_owner_override) THEN RAISE EXCEPTION 'assigned reviewer required'; END IF;
   IF NEW.action='approve' THEN
     SELECT count(*) INTO votes FROM approval_actions WHERE request_id=r.id AND step_id=s.id AND action='approve';
     IF votes>=s.required_approvals THEN
       SELECT id INTO next_step FROM approval_workflow_steps WHERE workflow_id=r.workflow_id AND sequence_no>s.sequence_no ORDER BY sequence_no LIMIT 1;
       IF next_step IS NULL THEN
         UPDATE approval_requests SET status='approved',decided_at=now(),version=version+1 WHERE id=r.id;
       ELSE
         UPDATE approval_requests SET current_step_id=next_step,assigned_to=NULL,version=version+1 WHERE id=r.id;
       END IF;
     ELSE
       UPDATE approval_requests SET version=version+1 WHERE id=r.id;
     END IF;
   ELSE
     UPDATE approval_requests SET status=CASE NEW.action WHEN 'reject' THEN 'rejected' ELSE 'returned' END,decided_at=now(),version=version+1 WHERE id=r.id;
   END IF;
 END IF;
 INSERT INTO audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(NEW.actor_id,'user','approval.'||NEW.action,'approval_request',r.id,jsonb_build_object('action_id',NEW.id,'step_id',s.id));
 RETURN NEW;
END $$;
CREATE TRIGGER apply_approval_action AFTER INSERT ON approval_actions FOR EACH ROW EXECUTE FUNCTION common_apply_approval_action();

CREATE FUNCTION common_guard_document_version() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF TG_OP='DELETE' THEN RAISE EXCEPTION 'document version is immutable'; END IF;
 IF OLD.scan_status='pending' AND NEW.scan_status IN ('clean','rejected') AND (to_jsonb(OLD)-'scan_status')=(to_jsonb(NEW)-'scan_status') THEN RETURN NEW; END IF;
 RAISE EXCEPTION 'document version is immutable';
END $$;
CREATE TRIGGER guard_document_version BEFORE UPDATE OR DELETE ON document_versions FOR EACH ROW EXECUTE FUNCTION common_guard_document_version();
CREATE FUNCTION common_guard_document_owner() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF OLD.owner_party_id<>NEW.owner_party_id OR OLD.created_by<>NEW.created_by OR OLD.document_type<>NEW.document_type THEN RAISE EXCEPTION 'document identity immutable'; END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER guard_document_owner BEFORE UPDATE ON documents FOR EACH ROW EXECUTE FUNCTION common_guard_document_owner();

CREATE FUNCTION common_guard_document_link() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE a applications%ROWTYPE; v application_versions%ROWTYPE; owner_party uuid; scan text;
BEGIN
 SELECT * INTO v FROM application_versions WHERE id=NEW.application_version_id;
 SELECT * INTO a FROM applications WHERE id=v.application_id FOR UPDATE;
 SELECT d.owner_party_id,dv.scan_status INTO owner_party,scan FROM document_versions dv JOIN documents d ON d.id=dv.document_id WHERE dv.id=NEW.document_version_id AND d.status='active';
 IF owner_party IS DISTINCT FROM a.party_id OR scan IS DISTINCT FROM 'clean' THEN RAISE EXCEPTION 'document ownership or scan mismatch'; END IF;
 IF EXISTS(SELECT 1 FROM approval_subjects sub JOIN approval_requests req ON req.subject_id=sub.id WHERE sub.application_version_id=v.id) THEN RAISE EXCEPTION 'submitted evidence is frozen'; END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER guard_document_link BEFORE INSERT ON document_links FOR EACH ROW EXECUTE FUNCTION common_guard_document_link();

CREATE FUNCTION common_guard_legal() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF TG_OP='DELETE' THEN
   IF OLD.status<>'draft' THEN RAISE EXCEPTION 'published legal document immutable'; END IF;
   RETURN OLD;
 END IF;
 IF TG_OP='INSERT' THEN
   IF NEW.status<>'draft' THEN RAISE EXCEPTION 'create draft first'; END IF;
   RETURN NEW;
 END IF;
 IF OLD.status='draft' AND NEW.status IN ('draft','published') THEN
   IF NEW.status='published' AND NOT common_is_owner(NEW.published_by) THEN RAISE EXCEPTION 'owner required'; END IF;
   RETURN NEW;
 END IF;
 IF OLD.status='published' AND NEW.status='retired' AND (to_jsonb(OLD)-'status'-'retired_at')=(to_jsonb(NEW)-'status'-'retired_at') THEN RETURN NEW; END IF;
 RAISE EXCEPTION 'published legal document immutable';
END $$;
CREATE TRIGGER guard_legal BEFORE INSERT OR UPDATE OR DELETE ON legal_documents FOR EACH ROW EXECUTE FUNCTION common_guard_legal();
CREATE FUNCTION common_guard_consent() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE l legal_documents%ROWTYPE;
BEGIN
 SELECT * INTO l FROM legal_documents WHERE id=NEW.legal_document_id FOR SHARE;
 IF l.status IS DISTINCT FROM 'published' OR l.effective_from>now() THEN RAISE EXCEPTION 'legal version not effective'; END IF;
 NEW.accepted_at:=now();
 RETURN NEW;
END $$;
CREATE TRIGGER guard_consent BEFORE INSERT ON user_consents FOR EACH ROW EXECUTE FUNCTION common_guard_consent();

CREATE TRIGGER immutable_approval_subjects BEFORE UPDATE OR DELETE ON approval_subjects FOR EACH ROW EXECUTE FUNCTION common_reject_mutation();
CREATE TRIGGER immutable_approval_actions BEFORE UPDATE OR DELETE ON approval_actions FOR EACH ROW EXECUTE FUNCTION common_reject_mutation();
CREATE TRIGGER immutable_document_links BEFORE UPDATE OR DELETE ON document_links FOR EACH ROW EXECUTE FUNCTION common_reject_mutation();
CREATE TRIGGER immutable_document_access_logs BEFORE UPDATE OR DELETE ON document_access_logs FOR EACH ROW EXECUTE FUNCTION common_reject_mutation();
CREATE TRIGGER immutable_audit_logs BEFORE UPDATE OR DELETE ON audit_logs FOR EACH ROW EXECUTE FUNCTION common_reject_mutation();
CREATE TRIGGER immutable_comments BEFORE UPDATE OR DELETE ON comments FOR EACH ROW EXECUTE FUNCTION common_reject_mutation();
CREATE TRIGGER immutable_user_consents BEFORE UPDATE OR DELETE ON user_consents FOR EACH ROW EXECUTE FUNCTION common_reject_mutation();
COMMIT;
