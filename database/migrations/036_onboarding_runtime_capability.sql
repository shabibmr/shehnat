BEGIN;
SET LOCAL search_path=pg_catalog,public;
-- Initial API capability: IAM and customer onboarding only. No production login created.
DO $$
BEGIN
 IF NOT EXISTS(SELECT 1 FROM pg_roles WHERE rolname='shehnat_api_onboarding') THEN
 CREATE ROLE shehnat_api_onboarding NOLOGIN NOINHERIT NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS;
 END IF;
 IF EXISTS(SELECT 1 FROM pg_roles WHERE rolname='shehnat_api_onboarding' AND (rolcanlogin OR rolinherit OR rolsuper OR rolcreatedb OR rolcreaterole OR rolreplication OR rolbypassrls)) OR EXISTS(SELECT 1 FROM pg_auth_members m JOIN pg_roles r ON r.oid=m.member WHERE r.rolname='shehnat_api_onboarding') THEN RAISE EXCEPTION 'unsafe onboarding capability'; END IF;
END $$;
GRANT USAGE ON SCHEMA public TO shehnat_api_onboarding;
GRANT SELECT (id,account_type,oidc_issuer,oidc_subject,status) ON public.users TO shehnat_api_onboarding;
GRANT SELECT (id,user_id,first_name,last_name,display_name,preferred_language,status,kyc_status,version) ON public.parties TO shehnat_api_onboarding;
GRANT SELECT (user_id,role_id,revoked_at) ON public.user_roles TO shehnat_api_onboarding;
GRANT SELECT (id,is_active) ON public.roles TO shehnat_api_onboarding;
GRANT SELECT (role_id,permission_id) ON public.role_permissions TO shehnat_api_onboarding;
GRANT SELECT (id,code) ON public.permissions TO shehnat_api_onboarding;
GRANT SELECT (id,iso2,iso3,name,phone_code,is_active) ON public.countries TO shehnat_api_onboarding;
GRANT SELECT (id,code,name,parent_id,is_active,sort_order) ON public.product_categories TO shehnat_api_onboarding;
GRANT SELECT (id,application_type,status,current_revision,version,party_id,created_at) ON public.applications TO shehnat_api_onboarding;
GRANT SELECT (id,document_type,status,created_at,owner_party_id) ON public.documents TO shehnat_api_onboarding;
GRANT EXECUTE ON FUNCTION public.iam_register_customer(text,text,text,text,text),public.iam_update_own_display_name(uuid,integer,text),public.iam_create_draft_application(uuid,text),public.kyc_upload_evidence(uuid,text,text,text,bigint,text,text,text),public.kyc_submit_identity(uuid,uuid,integer,date,uuid,uuid,text,text,uuid[],boolean,bytea,text,text),public.manager_submit_registration(uuid,uuid,integer,uuid,uuid,boolean,bytea,text,text) TO shehnat_api_onboarding;
DO $$
BEGIN
 IF has_schema_privilege('shehnat_api_onboarding','public','CREATE') OR has_function_privilege('shehnat_api_onboarding','public.ledger_post(text,text,jsonb,text,text,uuid,uuid)','EXECUTE') OR has_function_privilege('shehnat_api_onboarding','public.fund_listing(uuid,uuid,text,bigint,text)','EXECUTE') OR has_function_privilege('shehnat_api_onboarding','public.execute_overdue_treasury(uuid,uuid)','EXECUTE') THEN RAISE EXCEPTION 'unsafe onboarding capability grants'; END IF;
 IF EXISTS(SELECT 1 FROM pg_class c WHERE c.relnamespace='public'::regnamespace AND c.relkind IN ('r','p','v','m','f') AND (has_table_privilege('shehnat_api_onboarding',c.oid,'INSERT,UPDATE,DELETE,TRUNCATE') OR has_any_column_privilege('shehnat_api_onboarding',c.oid,'INSERT,UPDATE'))) THEN RAISE EXCEPTION 'unexpected direct onboarding writes'; END IF;
END $$;
COMMIT;
