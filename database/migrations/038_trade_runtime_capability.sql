BEGIN;
SET LOCAL search_path=public,pg_catalog;
DO $$
BEGIN
 IF NOT EXISTS(SELECT 1 FROM pg_roles WHERE rolname='shehnat_api_trade') THEN
 CREATE ROLE shehnat_api_trade NOLOGIN NOINHERIT NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS;
 END IF;
 IF EXISTS(SELECT 1 FROM pg_roles WHERE rolname='shehnat_api_trade' AND (rolcanlogin OR rolinherit OR rolsuper OR rolcreatedb OR rolcreaterole OR rolreplication OR rolbypassrls)) OR EXISTS(SELECT 1 FROM pg_auth_members m JOIN pg_roles r ON r.oid=m.member WHERE r.rolname='shehnat_api_trade') THEN RAISE EXCEPTION 'unsafe trade capability'; END IF;
END $$;
-- Lock and authorize listing details without granting UPDATE to the service.
CREATE FUNCTION public.trade_lock_listing_detail(p_actor uuid,p_listing uuid,p_staff boolean)
RETURNS public.listings LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE l public.listings%ROWTYPE;
BEGIN
 IF p_staff IS NULL THEN RAISE EXCEPTION 'invalid mode' USING ERRCODE='22023'; END IF;
 IF p_staff THEN
 IF NOT EXISTS(SELECT 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id AND ur.revoked_at IS NULL JOIN public.roles ro ON ro.id=ur.role_id AND ro.is_active JOIN public.role_permissions rp ON rp.role_id=ro.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE u.id=p_actor AND u.status='active' AND u.account_type='staff' AND pm.code='listing.review') THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 SELECT x.* INTO l FROM public.listings x JOIN public.listing_versions v ON v.listing_id=x.id AND v.revision=x.current_revision JOIN public.approval_subjects sub ON sub.listing_version_id=v.id JOIN public.approval_requests ar ON ar.subject_id=sub.id JOIN public.approval_workflow_steps s ON s.id=ar.current_step_id WHERE x.id=p_listing AND x.status='in_review' AND ar.status='pending' AND public.common_can_review(p_actor,ar.current_step_id) AND (ar.assigned_to=p_actor OR (public.common_is_owner(p_actor) AND s.allow_owner_override)) FOR SHARE OF x,ar;
 ELSE
 SELECT x.* INTO l FROM public.listings x JOIN public.parties p ON p.id=x.manager_party_id JOIN public.users u ON u.id=p.user_id WHERE x.id=p_listing AND u.id=p_actor AND u.status='active' AND u.account_type='customer' FOR SHARE OF x;
 END IF;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF p_staff THEN INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','listing.review_view','listing',l.id); END IF;
 RETURN l;
END $$;
REVOKE ALL ON FUNCTION public.trade_lock_listing_detail(uuid,uuid,boolean) FROM PUBLIC;
CREATE FUNCTION public.trade_read_review(p_actor uuid,p_request uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE ar public.approval_requests%ROWTYPE; lv public.listing_versions%ROWTYPE; l public.listings%ROWTYPE; s public.approval_workflow_steps%ROWTYPE; assessments jsonb;
BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id AND ur.revoked_at IS NULL JOIN public.roles ro ON ro.id=ur.role_id AND ro.is_active JOIN public.role_permissions rp ON rp.role_id=ro.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE u.id=p_actor AND u.status='active' AND u.account_type='staff' AND pm.code='listing.review') THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 SELECT * INTO ar FROM public.approval_requests WHERE id=p_request AND subject_type='listing_review' FOR SHARE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT * INTO STRICT s FROM public.approval_workflow_steps WHERE id=ar.current_step_id;
 IF ar.status<>'pending' OR NOT public.common_can_review(p_actor,s.id) OR (ar.assigned_to IS DISTINCT FROM p_actor AND NOT(public.common_is_owner(p_actor) AND s.allow_owner_override)) THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 SELECT v.* INTO STRICT lv FROM public.approval_subjects sub JOIN public.listing_versions v ON v.id=sub.listing_version_id WHERE sub.id=ar.subject_id;
 SELECT * INTO STRICT l FROM public.listings WHERE id=lv.listing_id FOR SHARE;
 IF l.status<>'in_review' OR l.current_revision<>lv.revision THEN RAISE EXCEPTION 'stale_review' USING ERRCODE='40001'; END IF;
 SELECT coalesce(jsonb_agg(jsonb_build_object('id',m.id,'market_price_cents',m.market_price_cents::text,'assessment',m.assessment,'outcome',m.outcome,'assessed_by',m.assessed_by,'created_at',m.created_at) ORDER BY m.created_at DESC,m.id DESC),'[]'::jsonb) INTO assessments FROM public.listing_market_assessments m WHERE m.listing_version_id=lv.id;
 RETURN jsonb_build_object('id',ar.id,'listingId',l.id,'revision',lv.revision,'version',ar.version,'assessments',assessments);
END $$;
REVOKE ALL ON FUNCTION public.trade_read_review(uuid,uuid) FROM PUBLIC;
GRANT USAGE ON SCHEMA public TO shehnat_api_trade;
-- Trusted backend query access only, never exposed as a client role.
GRANT SELECT ON public.listings,public.listing_versions,public.shipments,public.shipment_items,public.shipment_steps,public.shipment_step_requirements,public.shipment_stages,public.listing_parties,public.listing_plan_totals,public.listing_progress,public.listing_terms_offers,public.listing_terms_responses,public.listing_capital_summary,public.funding_requests TO shehnat_api_trade;
GRANT SELECT (listing_version_id,document_version_id,purpose) ON public.document_links TO shehnat_api_trade;
GRANT SELECT (id,code,revision,status) ON public.financial_rule_versions TO shehnat_api_trade;
GRANT SELECT (id,listing_version_id) ON public.approval_subjects TO shehnat_api_trade;
GRANT SELECT (id,subject_id,status,current_step_id,assigned_to,version) ON public.approval_requests TO shehnat_api_trade;
GRANT SELECT (id,allow_owner_override,required_permission_id,required_role_id) ON public.approval_workflow_steps TO shehnat_api_trade;
GRANT SELECT (id,code) ON public.roles TO shehnat_api_trade;
GRANT SELECT (party_id,restriction_type,effective_from,effective_to,released_at) ON public.party_restrictions TO shehnat_api_trade;
GRANT SELECT (id,party_id,kind) ON public.ledger_accounts TO shehnat_api_trade;
GRANT SELECT (account_id,balance_cents) ON public.ledger_balances TO shehnat_api_trade;
GRANT SELECT (account_id,transaction_id,amount_cents) ON public.ledger_entries TO shehnat_api_trade;
GRANT SELECT (id,kind,posted_at,status) ON public.ledger_transactions TO shehnat_api_trade;
GRANT SELECT (listing_id,party_id) ON public.contributions TO shehnat_api_trade;
GRANT SELECT (key,value,value_type,category,is_editable,version) ON public.system_settings TO shehnat_api_trade;
GRANT EXECUTE ON FUNCTION public.trade_lock_listing_detail(uuid,uuid,boolean),public.trade_read_review(uuid,uuid),public.trade_create_listing_draft(uuid),public.trade_save_listing_plan(uuid,uuid,jsonb),public.trade_submit_listing_for_review(uuid,uuid,integer),public.trade_recover_listing_review(uuid,uuid,integer),public.trade_reopen_listing(uuid,uuid,integer),public.trade_record_market_assessment(uuid,uuid,integer,bigint,text,text),public.trade_offer_listing_terms(uuid,uuid,integer,integer,integer,bigint,text),public.trade_respond_listing_terms(uuid,uuid,integer,uuid,text),public.listing_decide_review(uuid,uuid,integer,text,text),public.treasury_propose_overdue(uuid,uuid,bigint,text),public.treasury_review_request(uuid,uuid,integer,text,uuid,text),public.internal_funding_enabled(),public.fund_listing(uuid,uuid,text,bigint,text),public.execute_overdue_treasury(uuid,uuid) TO shehnat_api_trade;
DO $$
BEGIN
 IF has_schema_privilege('shehnat_api_trade','public','CREATE') OR has_function_privilege('shehnat_api_trade','public.ledger_post(text,text,jsonb,text,text,uuid,uuid)','EXECUTE') OR EXISTS(SELECT 1 FROM pg_class c WHERE c.relnamespace='public'::regnamespace AND c.relkind IN ('r','p','v','m','f') AND (has_table_privilege('shehnat_api_trade',c.oid,'INSERT,UPDATE,DELETE,TRUNCATE') OR has_any_column_privilege('shehnat_api_trade',c.oid,'INSERT,UPDATE'))) THEN RAISE EXCEPTION 'unsafe trade grants'; END IF;
END $$;
COMMIT;
