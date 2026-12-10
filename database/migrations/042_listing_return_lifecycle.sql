BEGIN;
SET LOCAL search_path=public,pg_catalog;
ALTER TABLE public.listings DROP CONSTRAINT listings_status_check;
ALTER TABLE public.listings ADD CONSTRAINT listings_status_check CHECK(status IN ('draft','in_review','returned','rejected','awaiting_terms','approved','live','withdrawn','cancelled','completed'));

CREATE OR REPLACE FUNCTION trade_guard_listing() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF NEW.status NOT IN ('draft','in_review','returned','rejected','awaiting_terms','approved','withdrawn','live') OR (NEW.status='live')<>(NEW.live_at IS NOT NULL) OR NEW.completed_at IS NOT NULL THEN RAISE EXCEPTION 'live funding adapter not enabled'; END IF;
 IF TG_OP='INSERT' THEN
   IF NEW.status<>'draft' OR NEW.approved_version_id IS NOT NULL THEN RAISE EXCEPTION 'listing must start draft'; END IF;
   RETURN NEW;
 END IF;
 IF OLD.manager_party_id<>NEW.manager_party_id OR OLD.listing_number<>NEW.listing_number OR OLD.created_by<>NEW.created_by THEN RAISE EXCEPTION 'listing identity immutable'; END IF;
 IF NEW.current_revision<>OLD.current_revision AND (OLD.status<>'draft' OR NEW.status<>'draft' OR NEW.current_revision<>OLD.current_revision+1) THEN RAISE EXCEPTION 'invalid revision change'; END IF;
 IF NEW.status<>OLD.status AND NOT ((OLD.status='draft' AND NEW.status IN ('in_review','withdrawn')) OR (OLD.status='in_review' AND NEW.status IN ('approved','returned','rejected','withdrawn')) OR (OLD.status='rejected' AND NEW.status='returned' AND EXISTS(SELECT 1 FROM public.listing_versions v JOIN public.approval_subjects sub ON sub.listing_version_id=v.id JOIN public.approval_requests ar ON ar.subject_id=sub.id WHERE v.listing_id=OLD.id AND v.revision=OLD.current_revision AND ar.status='returned')) OR (OLD.status='approved' AND NEW.status='live') OR (OLD.status IN ('returned','awaiting_terms') AND NEW.status IN ('draft','withdrawn'))) THEN RAISE EXCEPTION 'invalid listing transition'; END IF;
 IF NEW.status IN ('approved','live') THEN
 IF NOT EXISTS(SELECT 1 FROM listing_versions v JOIN approval_subjects s ON s.listing_version_id=v.id JOIN approval_requests r ON r.subject_id=s.id JOIN financial_rule_versions fr ON fr.id=v.financial_rule_version_id WHERE v.id=NEW.approved_version_id AND v.listing_id=NEW.id AND v.revision=NEW.current_revision AND r.status='approved' AND fr.status='approved' AND fr.effective_from<=now() AND (fr.effective_to IS NULL OR fr.effective_to>now())) THEN RAISE EXCEPTION 'approved review and financial rule required'; END IF;
 IF NEW.status='live' THEN
   IF OLD.status='live' AND (NEW.live_at IS DISTINCT FROM OLD.live_at OR NEW.approved_version_id IS DISTINCT FROM OLD.approved_version_id) THEN RAISE EXCEPTION 'live identity immutable'; END IF;
   IF NOT EXISTS(SELECT 1 FROM listing_versions lv JOIN contributions c ON c.listing_version_id=lv.id AND c.listing_id=NEW.id AND c.source='manager' AND c.party_id=NEW.manager_party_id WHERE lv.id=NEW.approved_version_id AND c.amount_cents=ceil(lv.funding_target_cents::numeric*lv.manager_capital_pct/100) AND NOT EXISTS(SELECT 1 FROM contribution_refunds WHERE contribution_id=c.id)) THEN RAISE EXCEPTION 'manager deposit required'; END IF;
 END IF;
 ELSIF NEW.approved_version_id IS NOT NULL THEN RAISE EXCEPTION 'unexpected approved revision'; END IF;
 IF NEW.status IN ('returned','rejected') AND OLD.status='in_review' AND NOT EXISTS(SELECT 1 FROM listing_versions v JOIN approval_subjects s ON s.listing_version_id=v.id JOIN approval_requests r ON r.subject_id=s.id WHERE v.listing_id=NEW.id AND v.revision=NEW.current_revision AND ((NEW.status='returned' AND r.status='returned') OR (NEW.status='rejected' AND r.status IN ('rejected','cancelled')))) THEN RAISE EXCEPTION 'terminal review required'; END IF;
 IF NEW.status='in_review' AND NOT EXISTS(SELECT 1 FROM listing_versions WHERE listing_id=NEW.id AND revision=NEW.current_revision) THEN RAISE EXCEPTION 'missing listing revision'; END IF;
 IF NEW.status='in_review' AND OLD.status='draft' AND EXISTS(SELECT 1 FROM listing_versions v JOIN approval_subjects s ON s.listing_version_id=v.id JOIN approval_requests r ON r.subject_id=s.id WHERE v.listing_id=NEW.id AND v.revision=NEW.current_revision) THEN RAISE EXCEPTION 'new revision required after review'; END IF;
 RETURN NEW;
END $$;

CREATE OR REPLACE FUNCTION common_apply_approval_action() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE r approval_requests%ROWTYPE; s approval_workflow_steps%ROWTYPE; v application_versions%ROWTYPE; a applications%ROWTYPE; next_step uuid; votes integer; owner_actor boolean; lv listing_versions%ROWTYPE; l listings%ROWTYPE; maker uuid; fr funding_requests%ROWTYPE;
BEGIN
 SELECT * INTO r FROM approval_requests WHERE id=NEW.request_id FOR UPDATE;
 IF r.status IS DISTINCT FROM 'pending' OR r.current_step_id IS DISTINCT FROM NEW.step_id OR r.workflow_id IS DISTINCT FROM NEW.workflow_id THEN RAISE EXCEPTION 'stale approval action'; END IF;
 SELECT * INTO s FROM approval_workflow_steps WHERE id=r.current_step_id;
 IF r.subject_type='treasury_funding' THEN
 SELECT f.* INTO fr FROM approval_subjects sub JOIN funding_requests f ON f.id=sub.funding_request_id WHERE sub.id=r.subject_id FOR UPDATE OF f;
 IF fr.status IS DISTINCT FROM 'proposed' OR fr.approval_request_id IS DISTINCT FROM r.id THEN RAISE EXCEPTION 'stale treasury proposal'; END IF;
 maker:=fr.requested_by;
 ELSIF r.subject_type='listing_review' THEN
 SELECT listing_ver.* INTO lv FROM approval_subjects sub JOIN listing_versions listing_ver ON listing_ver.id=sub.listing_version_id WHERE sub.id=r.subject_id;
 SELECT * INTO l FROM listings WHERE id=lv.listing_id FOR UPDATE;
 IF l.current_revision IS DISTINCT FROM lv.revision OR l.status IS DISTINCT FROM 'in_review' THEN RAISE EXCEPTION 'stale listing revision'; END IF;
 maker:=lv.created_by;
 ELSE
 SELECT av.* INTO v FROM approval_subjects sub JOIN application_versions av ON av.id=sub.application_version_id WHERE sub.id=r.subject_id;
 SELECT * INTO a FROM applications WHERE id=v.application_id FOR UPDATE;
 IF a.current_revision<>v.revision OR a.status NOT IN ('submitted','under_review') THEN RAISE EXCEPTION 'stale application revision'; END IF;
 maker:=v.submitted_by;
 END IF;
 owner_actor:=common_is_owner(NEW.actor_id);
 IF NOT common_can_review(NEW.actor_id,s.id) THEN RAISE EXCEPTION 'actor not authorised for step'; END IF;
 IF s.maker_checker AND NEW.actor_id IN (r.requested_by,maker) THEN RAISE EXCEPTION 'maker cannot decide own request'; END IF;
 IF r.subject_type='listing_review' AND NEW.action IN ('approve','reject','return') AND r.assigned_to IS DISTINCT FROM NEW.actor_id AND NOT (owner_actor AND s.allow_owner_override) THEN RAISE EXCEPTION 'assigned listing reviewer required'; END IF;
 IF r.subject_type='listing_review' AND NEW.action='approve' THEN
 IF NOT EXISTS(SELECT 1 FROM financial_rule_versions WHERE id=lv.financial_rule_version_id AND status='approved' AND effective_from<=now() AND (effective_to IS NULL OR effective_to>now())) THEN RAISE EXCEPTION 'approved effective financial rules required'; END IF;
 IF (SELECT outcome FROM listing_market_assessments WHERE listing_version_id=lv.id ORDER BY created_at DESC,id DESC LIMIT 1) IS DISTINCT FROM 'acceptable' THEN RAISE EXCEPTION 'acceptable market assessment required'; END IF;
 IF NOT EXISTS(SELECT 1 FROM parties p JOIN users u ON u.id=p.user_id JOIN party_roles pr ON pr.party_id=p.id AND pr.role_code='manager' AND pr.status='active' JOIN manager_profiles mp ON mp.party_id=p.id WHERE p.id=l.manager_party_id AND p.status='active' AND p.kyc_status='approved' AND u.status='active' AND mp.exposure_limit IS NOT NULL AND NOT EXISTS(SELECT 1 FROM party_restrictions x WHERE x.party_id=p.id AND x.restriction_type IN ('listing_block','account_suspension') AND x.effective_from<=now() AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.released_at IS NULL)) THEN RAISE EXCEPTION 'manager no longer eligible'; END IF;
 IF EXISTS(SELECT 1 FROM country_restrictions c WHERE ((c.country_id=lv.origin_country_id AND c.restriction_type IN ('shipment_origin','all')) OR (c.country_id=lv.destination_country_id AND c.restriction_type IN ('shipment_destination','all'))) AND c.effective_from<=now() AND (c.effective_to IS NULL OR c.effective_to>now()) AND c.revoked_at IS NULL) THEN RAISE EXCEPTION 'restricted shipment country'; END IF;
 IF EXISTS(SELECT 1 FROM listing_deposit_waivers WHERE listing_version_id=lv.id) OR EXISTS(SELECT 1 FROM listing_parties WHERE listing_version_id=lv.id AND is_shareholder) THEN RAISE EXCEPTION 'shareholder and waiver rules not activated'; END IF;
 END IF;
 IF r.subject_type='treasury_funding' AND NEW.action IN ('approve','reject','return') THEN
 IF NOT treasury_staff(NEW.actor_id) OR NEW.actor_id=fr.requested_by OR (r.assigned_to IS DISTINCT FROM NEW.actor_id AND NOT (owner_actor AND s.allow_owner_override)) THEN RAISE EXCEPTION 'independent assigned finance reviewer required'; END IF;
 IF NEW.action='approve' THEN PERFORM treasury_validate_overdue(fr.listing_id,fr.listing_version_id,fr.amount_cents); END IF;
 END IF;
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
 IF r.subject_type='listing_review' THEN
   IF (SELECT status FROM approval_requests WHERE id=r.id)='approved' THEN
     UPDATE listings SET status='approved',approved_version_id=lv.id,version=version+1 WHERE id=l.id;
     INSERT INTO ledger_accounts(code,kind,listing_id) VALUES('escrow:'||l.id,'escrow',l.id);
     INSERT INTO outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key) VALUES('listing.approved','listing',l.id,'listing:'||lv.id||':approved');
   ELSIF (SELECT status FROM approval_requests WHERE id=r.id) IN ('rejected','returned','cancelled') THEN
     UPDATE listings SET status=CASE WHEN (SELECT status FROM approval_requests WHERE id=r.id)='returned' THEN 'returned' ELSE 'rejected' END,version=version+1 WHERE id=l.id;
     INSERT INTO outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key) VALUES('listing.review_closed','listing',l.id,'listing:'||lv.id||':review_closed');
   END IF;
 END IF;
 IF r.subject_type='treasury_funding' THEN
 IF (SELECT status FROM approval_requests WHERE id=r.id)='approved' THEN UPDATE funding_requests SET status='approved' WHERE id=fr.id;
 ELSIF (SELECT status FROM approval_requests WHERE id=r.id) IN ('rejected','returned','cancelled') THEN UPDATE funding_requests SET status='rejected' WHERE id=fr.id; END IF;
 END IF;
 INSERT INTO audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(NEW.actor_id,'user','approval.'||NEW.action,'approval_request',r.id,jsonb_build_object('action_id',NEW.id,'step_id',s.id));
 RETURN NEW;
END $$;

CREATE OR REPLACE FUNCTION guard_listing_terms_response() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE r record; v listing_versions%ROWTYPE;
BEGIN
 SELECT o.*,l.id listing_id,l.status listing_status,l.current_revision,p.user_id,p.status party_status,p.kyc_status,a.status review_status,lv.revision original_revision INTO r
 FROM listing_terms_offers o JOIN listing_versions lv ON lv.id=o.listing_version_id JOIN listings l ON l.id=lv.listing_id JOIN parties p ON p.id=l.manager_party_id JOIN approval_requests a ON a.id=o.approval_request_id WHERE o.id=NEW.offer_id FOR UPDATE OF l;
 IF NOT FOUND OR r.user_id IS DISTINCT FROM NEW.actor_id OR r.party_status<>'active' OR r.kyc_status<>'approved' OR r.review_status<>'returned' OR r.expires_at<=now() OR NOT EXISTS(SELECT 1 FROM users WHERE id=NEW.actor_id AND status='active') THEN RAISE EXCEPTION 'invalid terms response'; END IF;
 IF NEW.decision='accept' THEN
 SELECT * INTO v FROM listing_versions WHERE id=NEW.accepted_version_id;
 IF NOT FOUND OR r.listing_status<>'draft' OR v.listing_id<>r.listing_id OR v.revision<>r.original_revision+1 OR v.revision<>r.current_revision OR v.created_by<>NEW.actor_id OR v.manager_capital_pct<>r.manager_capital_pct OR v.investor_profit_pct<>r.investor_profit_pct OR v.minimum_investment_cents<>r.minimum_investment_cents THEN RAISE EXCEPTION 'accepted terms mismatch'; END IF;
 ELSE
 IF r.listing_status<>'returned' OR r.current_revision<>r.original_revision THEN RAISE EXCEPTION 'stale terms response'; END IF;
 END IF;
 RETURN NEW;
END $$;

CREATE OR REPLACE FUNCTION trade_reopen_listing(p_actor uuid,p_listing uuid,p_version integer)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE pid uuid; l public.listings%ROWTYPE;
BEGIN
 SELECT p.id INTO pid FROM public.parties p JOIN public.users u ON u.id=p.user_id JOIN public.manager_profiles m ON m.party_id=p.id JOIN public.party_roles pr ON pr.party_id=p.id AND pr.role_code='manager' AND pr.status='active'
 WHERE u.id=p_actor AND u.account_type='customer' AND u.status='active' AND p.status='active' AND p.kyc_status='approved'
 AND EXISTS(SELECT 1 FROM public.user_roles ur JOIN public.roles ro ON ro.id=ur.role_id AND ro.is_active JOIN public.role_permissions rp ON rp.role_id=ro.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE ur.user_id=u.id AND ur.revoked_at IS NULL AND pm.code='listing.create')
 AND NOT EXISTS(SELECT 1 FROM public.party_restrictions x WHERE x.party_id=p.id AND x.restriction_type IN ('listing_block','account_suspension') AND x.effective_from<=now() AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.released_at IS NULL)
 FOR UPDATE OF p;
 IF NOT FOUND THEN RAISE EXCEPTION 'manager_required' USING ERRCODE='42501'; END IF;

 IF p_version IS NULL OR p_version<1 THEN RAISE EXCEPTION 'invalid_version' USING ERRCODE='22023'; END IF;
 UPDATE public.listings SET status='draft',version=version+1 WHERE id=p_listing AND manager_party_id=pid AND status='returned' AND version=p_version RETURNING * INTO l;
 IF NOT FOUND THEN RAISE EXCEPTION 'reopen_not_returned' USING ERRCODE='40001'; END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','listing.reopen','listing',l.id,jsonb_build_object('from','returned','to','draft','revision',l.current_revision));
 RETURN jsonb_build_object('id',l.id,'version',l.version,'status',l.status);
END $$;

CREATE OR REPLACE FUNCTION trade_respond_listing_terms(p_actor uuid,p_listing uuid,p_version integer,p_offer uuid,p_decision text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE pid uuid; l public.listings%ROWTYPE; o public.listing_terms_offers%ROWTYPE; lv public.listing_versions%ROWTYPE; ar public.approval_requests%ROWTYPE; sh public.shipments%ROWTYPE; st public.shipment_steps%ROWTYPE; vid uuid; sid uuid; stepid uuid; submitted jsonb;
BEGIN
 SELECT p.id INTO pid FROM public.parties p JOIN public.users u ON u.id=p.user_id JOIN public.manager_profiles m ON m.party_id=p.id JOIN public.party_roles pr ON pr.party_id=p.id AND pr.role_code='manager' AND pr.status='active'
 WHERE u.id=p_actor AND u.account_type='customer' AND u.status='active' AND p.status='active' AND p.kyc_status='approved'
 AND EXISTS(SELECT 1 FROM public.user_roles ur JOIN public.roles r ON r.id=ur.role_id AND r.is_active JOIN public.role_permissions rp ON rp.role_id=r.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE ur.user_id=u.id AND ur.revoked_at IS NULL AND pm.code='listing.create')
 AND NOT EXISTS(SELECT 1 FROM public.party_restrictions x WHERE x.party_id=p.id AND x.restriction_type IN ('listing_block','account_suspension') AND x.effective_from<=now() AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.released_at IS NULL)
 FOR UPDATE OF p;
 IF NOT FOUND THEN RAISE EXCEPTION 'manager_required' USING ERRCODE='42501'; END IF;


 IF p_version IS NULL OR p_version<1 OR p_offer IS NULL OR p_decision IS NULL OR p_decision NOT IN ('accept','decline') THEN RAISE EXCEPTION 'invalid_terms_response' USING ERRCODE='22023'; END IF;
 SELECT * INTO l FROM public.listings WHERE id=p_listing AND manager_party_id=pid FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT ofr.* INTO o FROM public.listing_terms_offers ofr JOIN public.listing_versions v ON v.id=ofr.listing_version_id WHERE ofr.id=p_offer AND v.listing_id=l.id FOR UPDATE OF ofr;
 IF NOT FOUND THEN RAISE EXCEPTION 'stale_terms_offer' USING ERRCODE='40001'; END IF;
 SELECT * INTO STRICT lv FROM public.listing_versions WHERE id=o.listing_version_id;
 SELECT * INTO STRICT ar FROM public.approval_requests WHERE id=o.approval_request_id;
 IF l.status<>'returned' OR l.version<>p_version OR lv.revision<>l.current_revision OR ar.status<>'returned' OR o.expires_at<=now() OR EXISTS(SELECT 1 FROM public.listing_terms_responses WHERE offer_id=o.id) THEN RAISE EXCEPTION 'stale_terms_offer' USING ERRCODE='40001'; END IF;
 IF p_decision='decline' THEN
 INSERT INTO public.listing_terms_responses(offer_id,actor_id,decision) VALUES(o.id,p_actor,'decline');
 UPDATE public.listings SET version=version+1 WHERE id=l.id;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','listing.terms_declined','listing',l.id,jsonb_build_object('offerId',o.id));
 RETURN jsonb_build_object('status','returned','version',l.version+1);
 END IF;
 IF EXISTS(SELECT 1 FROM public.listing_deposit_waivers WHERE listing_version_id=o.listing_version_id) THEN RAISE EXCEPTION 'waiver_not_supported' USING ERRCODE='23514'; END IF;
 UPDATE public.listings SET status='draft',version=version+1 WHERE id=l.id;
 INSERT INTO public.listing_versions(listing_id,revision,name,category_id,origin_country_id,destination_country_id,manager_capital_pct,investor_profit_pct,minimum_investment_cents,funding_target_cents,expected_sale_cents,cycle_days,product_certificate,financial_rule_version_id,terms_snapshot,created_by)
 SELECT listing_id,revision+1,name,category_id,origin_country_id,destination_country_id,o.manager_capital_pct,o.investor_profit_pct,o.minimum_investment_cents,funding_target_cents,expected_sale_cents,cycle_days,product_certificate,financial_rule_version_id,terms_snapshot||jsonb_build_object('acceptedOfferId',o.id::text),p_actor FROM public.listing_versions WHERE id=o.listing_version_id RETURNING id INTO vid;
 UPDATE public.listings SET current_revision=current_revision+1,version=version+1 WHERE id=l.id;
 INSERT INTO public.listing_parties(listing_version_id,role_code,party_id,counterparty_name,country_id,is_shareholder) SELECT vid,role_code,party_id,counterparty_name,country_id,is_shareholder FROM public.listing_parties WHERE listing_version_id=o.listing_version_id;
 FOR sh IN SELECT * FROM public.shipments WHERE listing_version_id=o.listing_version_id ORDER BY shipment_number LOOP
 INSERT INTO public.shipments(listing_version_id,shipment_number,name,planned_start_days,expected_goods_cost_cents,expected_sale_cents,container_description) VALUES(vid,sh.shipment_number,sh.name,sh.planned_start_days,sh.expected_goods_cost_cents,sh.expected_sale_cents,sh.container_description) RETURNING id INTO sid;
 INSERT INTO public.shipment_items(shipment_id,description,quantity,unit) SELECT sid,description,quantity,unit FROM public.shipment_items WHERE shipment_id=sh.id;
 FOR st IN SELECT * FROM public.shipment_steps WHERE shipment_id=sh.id ORDER BY sequence_no LOOP
 INSERT INTO public.shipment_steps(shipment_id,template_item_id,sequence_no,name,owner_kind,owner_user_id,planned_duration_days,planned_cost_cents,stage_id,verification_required) VALUES(sid,st.template_item_id,st.sequence_no,st.name,st.owner_kind,st.owner_user_id,st.planned_duration_days,st.planned_cost_cents,st.stage_id,st.verification_required) RETURNING id INTO stepid;
 INSERT INTO public.shipment_step_requirements(step_id,document_type,required) SELECT stepid,document_type,required FROM public.shipment_step_requirements WHERE step_id=st.id;
 END LOOP;
 END LOOP;
 INSERT INTO public.document_links(document_version_id,listing_version_id,purpose,linked_by) SELECT document_version_id,vid,purpose,p_actor FROM public.document_links WHERE listing_version_id=o.listing_version_id;
 INSERT INTO public.listing_terms_responses(offer_id,actor_id,decision,accepted_version_id) VALUES(o.id,p_actor,'accept',vid);
 submitted:=public.trade_submit_listing_for_review(p_actor,l.id,l.version+2);
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','listing.terms_accepted','listing',l.id,jsonb_build_object('offerId',o.id,'versionId',vid));
 RETURN (submitted-'approvalPendingIntegration')||jsonb_build_object('listingVersionId',vid);
END $$;

-- Reclassify only legacy returns with a matching immutable current review.
UPDATE public.listings l SET status='returned',version=l.version+1
WHERE l.status='rejected' AND EXISTS(SELECT 1 FROM public.listing_versions v JOIN public.approval_subjects sub ON sub.listing_version_id=v.id JOIN public.approval_requests ar ON ar.subject_id=sub.id WHERE v.listing_id=l.id AND v.revision=l.current_revision AND ar.status='returned');
COMMIT;
