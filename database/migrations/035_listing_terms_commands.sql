BEGIN;
SET LOCAL search_path=public,pg_catalog;
CREATE FUNCTION trade_offer_listing_terms(p_actor uuid,p_request uuid,p_version integer,p_capital integer,p_profit integer,p_minimum bigint,p_reason text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE ar public.approval_requests%ROWTYPE; lv public.listing_versions%ROWTYPE; l public.listings%ROWTYPE; s public.approval_workflow_steps%ROWTYPE; o public.listing_terms_offers%ROWTYPE;
BEGIN
 IF p_version IS NULL OR p_version<1 OR p_capital IS NULL OR p_capital NOT BETWEEN 20 AND 90 OR p_profit IS NULL OR p_profit NOT BETWEEN 40 AND 95 OR p_minimum IS NULL OR p_minimum NOT BETWEEN 1 AND 9999999999 OR p_reason IS NULL OR length(btrim(p_reason)) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid_terms_offer' USING ERRCODE='22023'; END IF;
 SELECT * INTO ar FROM public.approval_requests WHERE id=p_request AND subject_type='listing_review' FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT * INTO STRICT s FROM public.approval_workflow_steps WHERE id=ar.current_step_id;
 IF NOT EXISTS(SELECT 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id AND ur.revoked_at IS NULL JOIN public.roles ro ON ro.id=ur.role_id AND ro.is_active JOIN public.role_permissions rp ON rp.role_id=ro.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE u.id=p_actor AND u.status='active' AND u.account_type='staff' AND pm.code='listing.approve') OR NOT coalesce(public.common_can_review(p_actor,s.id),false) OR (ar.assigned_to IS DISTINCT FROM p_actor AND NOT (coalesce(public.common_is_owner(p_actor),false) AND s.allow_owner_override)) OR p_actor=ar.requested_by THEN RAISE EXCEPTION 'assigned_reviewer_required' USING ERRCODE='42501'; END IF;
 IF ar.status<>'pending' THEN RAISE EXCEPTION 'assigned_reviewer_required' USING ERRCODE='42501'; END IF;
 IF ar.version IS DISTINCT FROM p_version THEN RAISE EXCEPTION 'stale_version' USING ERRCODE='40001'; END IF;
 SELECT v.* INTO STRICT lv FROM public.approval_subjects sub JOIN public.listing_versions v ON v.id=sub.listing_version_id WHERE sub.id=ar.subject_id;
 SELECT * INTO STRICT l FROM public.listings WHERE id=lv.listing_id FOR UPDATE;
 IF l.status<>'in_review' OR l.current_revision<>lv.revision THEN RAISE EXCEPTION 'stale_review' USING ERRCODE='40001'; END IF;

 INSERT INTO public.listing_terms_offers(approval_request_id,listing_version_id,proposed_by,manager_capital_pct,investor_profit_pct,minimum_investment_cents,reason,expires_at) VALUES(ar.id,lv.id,p_actor,p_capital,p_profit,p_minimum,p_reason,now()+interval '14 days') RETURNING * INTO o;
 INSERT INTO public.approval_actions(request_id,workflow_id,step_id,actor_id,action,reason) VALUES(ar.id,ar.workflow_id,ar.current_step_id,p_actor,'return',p_reason);
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','listing.terms_offered','listing',l.id);
 RETURN to_jsonb(o)||jsonb_build_object('minimum_investment_cents',o.minimum_investment_cents::text);
END $$;
REVOKE ALL ON FUNCTION trade_offer_listing_terms(uuid,uuid,integer,integer,integer,bigint,text) FROM PUBLIC;
CREATE FUNCTION trade_respond_listing_terms(p_actor uuid,p_listing uuid,p_version integer,p_offer uuid,p_decision text)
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
 IF l.status<>'rejected' OR l.version<>p_version OR lv.revision<>l.current_revision OR ar.status<>'returned' OR o.expires_at<=now() OR EXISTS(SELECT 1 FROM public.listing_terms_responses WHERE offer_id=o.id) THEN RAISE EXCEPTION 'stale_terms_offer' USING ERRCODE='40001'; END IF;
 IF p_decision='decline' THEN
 INSERT INTO public.listing_terms_responses(offer_id,actor_id,decision) VALUES(o.id,p_actor,'decline');
 UPDATE public.listings SET version=version+1 WHERE id=l.id;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','listing.terms_declined','listing',l.id,jsonb_build_object('offerId',o.id));
 RETURN jsonb_build_object('status','rejected','version',l.version+1);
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
REVOKE ALL ON FUNCTION trade_respond_listing_terms(uuid,uuid,integer,uuid,text) FROM PUBLIC;
COMMIT;
