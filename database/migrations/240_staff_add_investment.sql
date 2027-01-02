BEGIN;
-- ADW-014: staff add an investment from an investor's Wallet without that
-- investor's login. One staff member records it with the investor's signed consent
-- and a different one approves; approval posts the journal. Both need treasury.manage,
-- and USD 10,000 or more needs the owner, as for bank top-ups. All existing funding
-- gates, limits and eligibility checks still apply, and no balance is edited directly.

CREATE TABLE public.staff_investments(
 id uuid PRIMARY KEY DEFAULT uuidv7(),
 party_id uuid NOT NULL REFERENCES public.parties(id),
 listing_id uuid NOT NULL REFERENCES public.listings(id),
 listing_version_id uuid NOT NULL,
 rule_version_id uuid NOT NULL REFERENCES public.financial_rule_versions(id),
 amount_cents bigint NOT NULL CHECK(amount_cents BETWEEN 1 AND 9999999999),
 consent_document_version_id uuid NOT NULL UNIQUE REFERENCES public.document_versions(id),
 consent_signed_on date NOT NULL,
 request_key text NOT NULL CHECK(length(request_key) BETWEEN 1 AND 100),
 status text NOT NULL DEFAULT 'pending' CHECK(status IN ('pending','approved','rejected')),
 version integer NOT NULL DEFAULT 1 CHECK(version>0),
 recorded_by uuid NOT NULL REFERENCES public.users(id),
 recorded_at timestamptz NOT NULL DEFAULT now(),
 decided_by uuid REFERENCES public.users(id),
 decided_at timestamptz,
 decision_reason text,
 contribution_id uuid UNIQUE REFERENCES public.contributions(id),
 FOREIGN KEY(listing_version_id,listing_id) REFERENCES public.listing_versions(id,listing_id),
 UNIQUE(recorded_by,request_key),
 CHECK(decided_by IS NULL OR decided_by<>recorded_by),
 CHECK((status='pending')=(decided_by IS NULL AND decided_at IS NULL)),
 CHECK((status='approved')=(contribution_id IS NOT NULL))
);
CREATE INDEX ix_staff_investments_queue ON public.staff_investments(status,id);
REVOKE ALL ON public.staff_investments FROM PUBLIC;

CREATE FUNCTION public.guard_staff_investment() RETURNS trigger
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF TG_OP='INSERT' THEN
  IF NEW.status<>'pending' THEN RAISE EXCEPTION 'staff investment starts pending' USING ERRCODE='23514'; END IF;
  RETURN NEW;
 END IF;
 IF OLD.status<>'pending' OR NEW.status NOT IN ('approved','rejected') OR NEW.version<>OLD.version+1
  OR (to_jsonb(OLD)-'status'-'version'-'decided_by'-'decided_at'-'decision_reason'-'contribution_id')
   <>(to_jsonb(NEW)-'status'-'version'-'decided_by'-'decided_at'-'decision_reason'-'contribution_id')
 THEN RAISE EXCEPTION 'staff investment immutable' USING ERRCODE='23514'; END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER guard_staff_investment BEFORE INSERT OR UPDATE ON public.staff_investments FOR EACH ROW EXECUTE FUNCTION public.guard_staff_investment();
CREATE TRIGGER immutable_staff_investment_delete BEFORE DELETE ON public.staff_investments FOR EACH ROW EXECUTE FUNCTION public.common_reject_mutation();
CREATE TRIGGER immutable_staff_investment_truncate BEFORE TRUNCATE ON public.staff_investments FOR EACH STATEMENT EXECUTE FUNCTION public.common_reject_mutation();

-- True only for the exact contribution of a pending entry, posted by a different staff member.
CREATE FUNCTION public.staff_investment_authorizes(p_party uuid,p_listing uuid,p_version uuid,p_amount bigint,p_actor uuid,p_journal uuid) RETURNS boolean
LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT EXISTS(SELECT 1 FROM public.staff_investments s JOIN public.ledger_transactions t ON t.idempotency_key='staff-investment:'||s.id
  WHERE t.id=p_journal AND s.status='pending' AND s.party_id=p_party AND s.listing_id=p_listing AND s.listing_version_id=p_version AND s.amount_cents=p_amount
   AND s.recorded_by<>p_actor AND public.staff_holds_permission(p_actor,'treasury.manage') AND (p_amount<1000000 OR public.common_is_owner(p_actor)));
$$;

-- Why this party cannot invest now, whatever the deal. Mirrors guard_internal_contribution.
CREATE FUNCTION public.staff_investment_party_block(p_party uuid) RETURNS text
LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT CASE WHEN NOT EXISTS(SELECT 1 FROM public.parties p JOIN public.users u ON u.id=p.user_id JOIN public.party_roles r ON r.party_id=p.id AND r.role_code='investor' AND r.status='active'
   WHERE p.id=p_party AND u.status='active' AND u.account_type='customer' AND p.status='active' AND p.kyc_status='approved'
    AND EXISTS(SELECT 1 FROM public.user_roles ur JOIN public.roles ro ON ro.id=ur.role_id AND ro.is_active JOIN public.role_permissions rp ON rp.role_id=ro.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE ur.user_id=u.id AND ur.revoked_at IS NULL AND pm.code='investment.create')
    AND NOT EXISTS(SELECT 1 FROM public.country_restrictions c WHERE c.country_id=p.residence_country_id AND c.restriction_type IN ('investment','all') AND c.effective_from<=now() AND (c.effective_to IS NULL OR c.effective_to>now()) AND c.revoked_at IS NULL)) THEN 'party_not_eligible'
  WHEN EXISTS(SELECT 1 FROM public.party_restrictions x WHERE x.party_id=p_party AND x.restriction_type IN ('wallet_hold','account_suspension','investment_block','listing_block') AND x.effective_from<=now() AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.released_at IS NULL) THEN 'investment_restricted'
  WHEN public.kyc_renewal_enabled() AND public.party_identity_expiry(p_party)<current_date THEN 'id_expired' END;
$$;

-- Live deals with room left whose approved terms and rules are in force.
CREATE FUNCTION public.staff_investment_open_deals()
RETURNS TABLE(listing_id uuid,listing_version_id uuid,rule_version_id uuid,rule_code text,rule_revision integer,manager_party_id uuid,remaining_cents numeric)
LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT l.id,v.id,fr.id,fr.code,fr.revision,l.manager_party_id,v.funding_target_cents-coalesce((SELECT sum(c.amount_cents) FROM public.contributions c WHERE c.listing_id=l.id),0)
 FROM public.listings l JOIN public.listing_versions v ON v.id=l.approved_version_id JOIN public.financial_rule_versions fr ON fr.id=v.financial_rule_version_id
 WHERE l.status='live' AND fr.status='approved' AND fr.effective_from<=now() AND (fr.effective_to IS NULL OR fr.effective_to>now())
  AND v.funding_target_cents>coalesce((SELECT sum(c.amount_cents) FROM public.contributions c WHERE c.listing_id=l.id),0)
  AND NOT EXISTS(SELECT 1 FROM public.listing_deposit_waivers w WHERE w.listing_version_id=v.id) AND NOT EXISTS(SELECT 1 FROM public.listing_parties x WHERE x.listing_version_id=v.id AND x.is_shareholder)
  AND (public.shareholder_funding_enabled() OR NOT EXISTS(SELECT 1 FROM public.listing_shareholder_approvals s WHERE s.listing_version_id=v.id));
$$;

CREATE FUNCTION public.staff_investment_wallet_balance(p_party uuid) RETURNS numeric
LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$ SELECT coalesce(sum(balance_cents),0) FROM public.ledger_balances WHERE party_id=p_party AND kind='wallet' $$;

CREATE FUNCTION public.staff_investment_block(p_party uuid,p_listing uuid,p_version uuid,p_amount bigint) RETURNS text
LANGUAGE plpgsql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE d record; blocked text; minimum bigint;
BEGIN
 blocked:=public.staff_investment_party_block(p_party); IF blocked IS NOT NULL THEN RETURN blocked; END IF;
 SELECT * INTO d FROM public.staff_investment_open_deals() x WHERE x.listing_id=p_listing;
 IF NOT FOUND THEN RETURN 'deal_not_open'; END IF;
 IF d.listing_version_id<>p_version THEN RETURN 'deal_terms_changed'; END IF;
 IF d.manager_party_id=p_party THEN RETURN 'own_deal'; END IF;
 SELECT minimum_investment_cents INTO minimum FROM public.listing_versions WHERE id=p_version;
 IF p_amount>d.remaining_cents OR (p_amount<minimum AND p_amount<>d.remaining_cents) THEN RETURN 'amount_outside_limits'; END IF;
 IF public.staff_investment_wallet_balance(p_party)<p_amount THEN RETURN 'wallet_too_low'; END IF;
 RETURN NULL;
END $$;

CREATE FUNCTION public.staff_investment_options(p_actor uuid,p_party uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE investor jsonb;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF p_party IS NOT NULL THEN
  SELECT jsonb_build_object('partyId',p.id,'partyNumber',p.party_number,'displayName',p.display_name,'legalName',concat_ws(' ',p.first_name,p.middle_name,p.last_name),
   'walletBalanceCents',public.staff_investment_wallet_balance(p.id)::text,'blockedReason',public.staff_investment_party_block(p.id)) INTO investor FROM public.parties p WHERE p.id=p_party;
  IF investor IS NULL THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 END IF;
 RETURN jsonb_build_object('enabled',public.internal_funding_enabled(),'ownerApprovalCents','1000000','investor',investor,
  'deals',coalesce((SELECT jsonb_agg(jsonb_build_object('listingId',d.listing_id,'listingVersionId',d.listing_version_id,'number',l.listing_number,'name',v.name,'brokerName',b.display_name,
    'targetCents',v.funding_target_cents::text,'remainingCents',d.remaining_cents::text,'minimumCents',v.minimum_investment_cents::text,'investorProfitPct',v.investor_profit_pct::text,'cycleDays',v.cycle_days,
    'ruleCode',d.rule_code,'ruleRevision',d.rule_revision,'ownDeal',coalesce(d.manager_party_id=p_party,false)) ORDER BY l.live_at DESC,l.id)
   FROM public.staff_investment_open_deals() d JOIN public.listings l ON l.id=d.listing_id JOIN public.listing_versions v ON v.id=d.listing_version_id JOIN public.parties b ON b.id=d.manager_party_id),'[]'::jsonb));
END $$;

CREATE FUNCTION public.staff_investment_upload_consent(p_actor uuid,p_party uuid,p_filename text,p_mime text,p_size bigint,p_hash text,p_storage text,p_key text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE did uuid; vid uuid; blocked text;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF NOT public.internal_funding_enabled() THEN RAISE EXCEPTION 'internal funding disabled' USING ERRCODE='55000'; END IF;
 blocked:=public.staff_investment_party_block(p_party);
 IF blocked IS NOT NULL THEN RAISE EXCEPTION '%',blocked USING ERRCODE='23514'; END IF;
 IF p_mime IS NULL OR p_mime NOT IN ('application/pdf','image/jpeg','image/png') OR length(coalesce(p_filename,'')) NOT BETWEEN 1 AND 200
  OR p_size IS NULL OR p_size NOT BETWEEN 1 AND 5242880 OR coalesce(p_hash,'') !~ '^[0-9a-f]{64}$'
  OR length(btrim(coalesce(p_storage,'')))=0 OR length(btrim(coalesce(p_key,'')))=0 THEN RAISE EXCEPTION 'invalid evidence metadata' USING ERRCODE='22023'; END IF;
 INSERT INTO public.documents(owner_party_id,document_type,created_by) VALUES(p_party,'investment_consent',p_actor) RETURNING id INTO did;
 INSERT INTO public.document_versions(document_id,revision,original_filename,mime_type,size_bytes,sha256,storage_key,encryption_key_id,scan_status,uploaded_by)
 VALUES(did,1,p_filename,p_mime,p_size,p_hash,p_storage,p_key,'clean',p_actor) RETURNING id INTO vid;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','document.upload','document_version',vid);
 RETURN jsonb_build_object('documentVersionId',vid);
END $$;

CREATE FUNCTION public.staff_investment_record(p_actor uuid,p_party uuid,p_listing uuid,p_version uuid,p_amount bigint,p_signed date,p_consent uuid,p_key text,p_request text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE s public.staff_investments%ROWTYPE; blocked text;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 PERFORM pg_advisory_xact_lock(hashtextextended('staff-investment:'||p_actor||':'||coalesce(p_key,''),0));
 SELECT * INTO s FROM public.staff_investments WHERE recorded_by=p_actor AND request_key=p_key;
 IF FOUND THEN
  IF s.party_id IS DISTINCT FROM p_party OR s.listing_id IS DISTINCT FROM p_listing OR s.listing_version_id IS DISTINCT FROM p_version OR s.amount_cents IS DISTINCT FROM p_amount
   OR s.consent_signed_on IS DISTINCT FROM p_signed OR s.consent_document_version_id IS DISTINCT FROM p_consent THEN RAISE EXCEPTION 'idempotency conflict' USING ERRCODE='40001'; END IF;
  RETURN jsonb_build_object('id',s.id,'status',s.status,'version',s.version,'replayed',true);
 END IF;
 IF NOT public.internal_funding_enabled() THEN RAISE EXCEPTION 'internal funding disabled' USING ERRCODE='55000'; END IF;
 IF p_key IS NULL OR length(p_key) NOT BETWEEN 1 AND 100 OR p_amount IS NULL OR p_amount NOT BETWEEN 1 AND 9999999999
  OR p_signed IS NULL OR p_signed>(now() AT TIME ZONE 'Asia/Dubai')::date THEN RAISE EXCEPTION 'invalid staff investment' USING ERRCODE='22023'; END IF;
 blocked:=public.staff_investment_block(p_party,p_listing,p_version,p_amount);
 IF blocked IS NOT NULL THEN RAISE EXCEPTION '%',blocked USING ERRCODE='23514'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.document_versions v JOIN public.documents d ON d.id=v.document_id WHERE v.id=p_consent AND d.owner_party_id=p_party AND d.document_type='investment_consent'
   AND d.status='active' AND v.scan_status='clean' AND v.uploaded_by=p_actor) OR EXISTS(SELECT 1 FROM public.staff_investments WHERE consent_document_version_id=p_consent)
 THEN RAISE EXCEPTION 'invalid_investment_consent' USING ERRCODE='23514'; END IF;
 INSERT INTO public.staff_investments(party_id,listing_id,listing_version_id,rule_version_id,amount_cents,consent_document_version_id,consent_signed_on,request_key,recorded_by)
 SELECT p_party,p_listing,p_version,d.rule_version_id,p_amount,p_consent,p_signed,p_key,p_actor FROM public.staff_investment_open_deals() d WHERE d.listing_id=p_listing RETURNING * INTO STRICT s;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,request_id,details) VALUES(p_actor,'user','staff_investment.record','staff_investment',s.id,p_request,
  jsonb_build_object('partyId',s.party_id,'listingId',s.listing_id,'amountCents',s.amount_cents::text));
 RETURN jsonb_build_object('id',s.id,'status',s.status,'version',s.version,'replayed',false);
END $$;

CREATE FUNCTION public.staff_investment_list(p_actor uuid,p_status text,p_after uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE items jsonb;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF p_status IS NULL OR p_status NOT IN ('pending','approved','rejected') THEN RAISE EXCEPTION 'invalid filter' USING ERRCODE='22023'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.id),'[]'::jsonb) INTO items FROM (
  SELECT s.id,p.id "partyId",p.party_number "partyNumber",p.display_name "partyName",l.listing_number "listingNumber",v.name "dealName",s.amount_cents::text "amountCents",s.recorded_at "recordedAt",s.recorded_by=p_actor "recordedByYou"
  FROM public.staff_investments s JOIN public.parties p ON p.id=s.party_id JOIN public.listings l ON l.id=s.listing_id JOIN public.listing_versions v ON v.id=s.listing_version_id
  WHERE s.status=p_status AND (p_after IS NULL OR s.id>p_after) ORDER BY s.id LIMIT 51) q;
 RETURN jsonb_build_object('items',CASE WHEN jsonb_array_length(items)>50 THEN items-50 ELSE items END,'nextCursor',CASE WHEN jsonb_array_length(items)>50 THEN items->49->>'id' END);
END $$;

CREATE FUNCTION public.staff_investment_detail(p_actor uuid,p_id uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE s public.staff_investments%ROWTYPE; blocked text; can_decide boolean; owner_needed boolean; result jsonb;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 SELECT * INTO s FROM public.staff_investments WHERE id=p_id;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF s.status='pending' THEN blocked:=public.staff_investment_block(s.party_id,s.listing_id,s.listing_version_id,s.amount_cents); END IF;
 owner_needed:=s.amount_cents>=1000000; can_decide:=s.status='pending' AND s.recorded_by<>p_actor;
 SELECT jsonb_build_object('id',s.id,'partyId',p.id,'partyNumber',p.party_number,'partyName',p.display_name,'partyLegalName',concat_ws(' ',p.first_name,p.middle_name,p.last_name),
  'listingId',l.id,'listingNumber',l.listing_number,'dealName',v.name,'amountCents',s.amount_cents::text,'status',s.status,'version',s.version,'recordedAt',s.recorded_at,'recordedByYou',s.recorded_by=p_actor,
  'recordedByName',(SELECT coalesce(staff_display_name,email) FROM public.users WHERE id=s.recorded_by),'decidedByName',(SELECT coalesce(staff_display_name,email) FROM public.users WHERE id=s.decided_by),
  'consentSignedOn',s.consent_signed_on,'consentMimeType',(SELECT mime_type FROM public.document_versions WHERE id=s.consent_document_version_id),
  'walletBalanceCents',public.staff_investment_wallet_balance(s.party_id)::text,'decidedAt',s.decided_at,'decisionReason',s.decision_reason,
  'transactionId',(SELECT ledger_transaction_id FROM public.contributions WHERE id=s.contribution_id),'ownerApprovalRequired',owner_needed,'enabled',public.internal_funding_enabled(),
  'canDecide',can_decide,'canApprove',can_decide AND blocked IS NULL AND public.internal_funding_enabled() AND (NOT owner_needed OR public.common_is_owner(p_actor)),'blockedReason',blocked)
 INTO result FROM public.parties p,public.listings l,public.listing_versions v WHERE p.id=s.party_id AND l.id=s.listing_id AND v.id=s.listing_version_id;
 RETURN result;
END $$;

CREATE FUNCTION public.staff_investment_consent(p_actor uuid,p_id uuid,p_request text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE result jsonb; version_id uuid;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 SELECT jsonb_build_object('storage_key',v.storage_key,'encryption_key_id',v.encryption_key_id,'sha256',v.sha256,'mime_type',v.mime_type,'size_bytes',v.size_bytes::text),v.id INTO result,version_id
 FROM public.staff_investments s JOIN public.document_versions v ON v.id=s.consent_document_version_id WHERE s.id=p_id;
 IF result IS NULL THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 INSERT INTO public.document_access_logs(document_version_id,actor_id,action,request_id) VALUES(version_id,p_actor,'download',p_request);
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,request_id) VALUES(p_actor,'user','staff_investment.consent_download','staff_investment',p_id,p_request);
 RETURN result;
END $$;

CREATE FUNCTION public.staff_investment_decide(p_actor uuid,p_id uuid,p_version integer,p_action text,p_reason text,p_consent_confirmed boolean,p_request text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE s public.staff_investments%ROWTYPE; v public.listing_versions%ROWTYPE; fr public.financial_rule_versions%ROWTYPE; blocked text; wallet uuid; escrow uuid; journal uuid; cid uuid; raised numeric; result jsonb;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF p_action IS NULL OR p_action NOT IN ('approve','reject') OR p_version IS NULL OR p_version<1 OR length(coalesce(p_reason,''))>1000
  OR (p_action='reject' AND length(btrim(coalesce(p_reason,'')))=0) THEN RAISE EXCEPTION 'invalid decision' USING ERRCODE='22023'; END IF;
 SELECT * INTO s FROM public.staff_investments WHERE id=p_id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF s.recorded_by=p_actor THEN RAISE EXCEPTION 'independent_approval_required' USING ERRCODE='42501'; END IF;
 IF s.status<>'pending' THEN
  IF s.decided_by=p_actor AND s.status=(CASE p_action WHEN 'approve' THEN 'approved' ELSE 'rejected' END) AND s.version=p_version+1 THEN RETURN jsonb_build_object('id',s.id,'status',s.status,'version',s.version,'replayed',true); END IF;
  RAISE EXCEPTION 'stale staff investment' USING ERRCODE='40001';
 END IF;
 IF s.version<>p_version THEN RAISE EXCEPTION 'stale staff investment' USING ERRCODE='40001'; END IF;
 IF p_action='approve' THEN
  IF NOT public.internal_funding_enabled() THEN RAISE EXCEPTION 'internal funding disabled' USING ERRCODE='55000'; END IF;
  IF p_consent_confirmed IS NOT TRUE THEN RAISE EXCEPTION 'consent_confirmation_required' USING ERRCODE='23514'; END IF;
  IF s.amount_cents>=1000000 AND NOT public.common_is_owner(p_actor) THEN RAISE EXCEPTION 'owner_approval_required' USING ERRCODE='42501'; END IF;
  -- Same lock order as an investor's own funding command: party, deal, then ledger accounts.
  PERFORM 1 FROM public.parties p JOIN public.users u ON u.id=p.user_id WHERE p.id=s.party_id FOR UPDATE OF p FOR SHARE OF u;
  PERFORM 1 FROM public.listings WHERE id=s.listing_id FOR UPDATE;
  blocked:=public.staff_investment_block(s.party_id,s.listing_id,s.listing_version_id,s.amount_cents);
  IF blocked IS NOT NULL THEN RAISE EXCEPTION '%',blocked USING ERRCODE='23514'; END IF;
  SELECT * INTO STRICT v FROM public.listing_versions WHERE id=s.listing_version_id FOR SHARE;
  SELECT * INTO STRICT fr FROM public.financial_rule_versions WHERE id=s.rule_version_id FOR SHARE;
  SELECT id INTO STRICT wallet FROM public.ledger_accounts WHERE party_id=s.party_id AND kind='wallet';
  SELECT id INTO STRICT escrow FROM public.ledger_accounts WHERE listing_id=s.listing_id AND kind='escrow';
  BEGIN
   journal:=public.ledger_post('listing_investor_funding','staff-investment:'||s.id,jsonb_build_array(
    jsonb_build_object('account_id',wallet,'amount_cents',(-s.amount_cents)::text),jsonb_build_object('account_id',escrow,'amount_cents',s.amount_cents::text)),s.listing_id::text,NULL,p_actor);
  EXCEPTION WHEN raise_exception THEN
   -- A withdrawal can take the money between the check and the account lock.
   IF SQLERRM='insufficient funds' THEN RAISE EXCEPTION 'wallet_too_low' USING ERRCODE='23514'; END IF;
   RAISE;
  END;
  INSERT INTO public.contributions(listing_id,listing_version_id,source,party_id,source_account_id,amount_cents,ledger_transaction_id,created_by)
  VALUES(s.listing_id,v.id,'investor',s.party_id,wallet,s.amount_cents,journal,p_actor) RETURNING id INTO cid;
  INSERT INTO public.investment_review_receipts(contribution_id,listing_version_id,rule_version_id,review)
  SELECT cid,v.id,fr.id,jsonb_build_object('accepted',jsonb_build_object('listingVersionId',v.id,'ruleCode',fr.code,'ruleRevision',fr.revision,'riskAcknowledged',true),
   'fundingTargetCents',v.funding_target_cents::text,'minimumInvestmentCents',v.minimum_investment_cents::text,'investorProfitPct',v.investor_profit_pct::text,'managerCapitalPct',v.manager_capital_pct::text,
   'shareholderListing',coalesce(sd.shareholder_listing,false),'depositWaived',coalesce(sd.deposit_waived,false),'standInCents',sd.stand_in_cents,'standInBps',sd.stand_in_bps,'shareholderShareBps',sd.shareholder_share_bps,'reserveShareBps',sd.reserve_share_bps,
   'staffInvestment',jsonb_build_object('id',s.id,'consentDocumentVersionId',s.consent_document_version_id,'consentSignedOn',s.consent_signed_on,'recordedBy',s.recorded_by,'approvedBy',p_actor))
  FROM (SELECT 1) q LEFT JOIN public.approved_shareholder_disclosure sd ON sd.listing_version_id=v.id;
  SELECT coalesce(sum(amount_cents),0) INTO raised FROM public.contributions WHERE listing_id=s.listing_id;
  INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,request_id) VALUES(p_actor,'user','listing.investor_funding','contribution',cid,p_request);
  INSERT INTO public.outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key,payload) VALUES('listing.funded','listing',s.listing_id,'contribution:'||cid,jsonb_build_object('contributionId',cid,'fullyFunded',raised=v.funding_target_cents));
 END IF;
 UPDATE public.staff_investments SET status=CASE p_action WHEN 'approve' THEN 'approved' ELSE 'rejected' END,version=version+1,decided_by=p_actor,decided_at=now(),decision_reason=nullif(btrim(coalesce(p_reason,'')),''),contribution_id=cid WHERE id=s.id RETURNING * INTO s;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,request_id,details) VALUES(p_actor,'user','staff_investment.'||p_action,'staff_investment',s.id,p_request,
  jsonb_build_object('reason',s.decision_reason,'amountCents',s.amount_cents::text,'contributionId',cid));
 RETURN jsonb_build_object('id',s.id,'status',s.status,'version',s.version,'replayed',false);
END $$;

REVOKE ALL ON FUNCTION public.guard_staff_investment(),public.staff_investment_authorizes(uuid,uuid,uuid,bigint,uuid,uuid),public.staff_investment_party_block(uuid),public.staff_investment_open_deals(),public.staff_investment_wallet_balance(uuid),public.staff_investment_block(uuid,uuid,uuid,bigint),
 public.staff_investment_options(uuid,uuid),public.staff_investment_upload_consent(uuid,uuid,text,text,bigint,text,text,text),public.staff_investment_record(uuid,uuid,uuid,uuid,bigint,date,uuid,text,text),
 public.staff_investment_list(uuid,text,uuid),public.staff_investment_detail(uuid,uuid),public.staff_investment_consent(uuid,uuid,text),public.staff_investment_decide(uuid,uuid,integer,text,text,boolean,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.staff_investment_options(uuid,uuid),public.staff_investment_upload_consent(uuid,uuid,text,text,bigint,text,text,text),public.staff_investment_record(uuid,uuid,uuid,uuid,bigint,date,uuid,text,text),
 public.staff_investment_list(uuid,text,uuid),public.staff_investment_detail(uuid,uuid),public.staff_investment_consent(uuid,uuid,text),public.staff_investment_decide(uuid,uuid,integer,text,text,boolean,text) TO shehnat_api_trade;

-- The latest contribution guard, changed only where an investor's contribution had
-- to be created by that investor: an authorized staff entry is now also accepted.
CREATE OR REPLACE FUNCTION public.guard_internal_contribution()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'pg_catalog', 'public', 'pg_temp'
AS $function$
DECLARE l public.listings%ROWTYPE; v public.listing_versions%ROWTYPE; w uuid; esc uuid; raised numeric; remaining numeric; due numeric;
BEGIN
 IF NOT public.internal_funding_enabled() THEN RAISE EXCEPTION 'internal funding disabled'; END IF;
 IF NEW.source='treasury' THEN
 IF NOT treasury_funding_enabled() THEN RAISE EXCEPTION 'treasury execution disabled'; END IF;
 IF EXISTS(SELECT 1 FROM public.funding_requests f WHERE f.id=NEW.funding_request_id AND f.request_type='overrun_fill') THEN
  PERFORM public.overrun_validate_contribution(NEW.funding_request_id,NEW.listing_id,NEW.listing_version_id,NEW.amount_cents,NEW.created_by);
 ELSE
 IF EXISTS(SELECT 1 FROM public.funding_requests WHERE id=NEW.funding_request_id AND request_type='waiver_stand_in') THEN
   PERFORM 1 FROM public.listings WHERE id=NEW.listing_id FOR UPDATE;
   IF NOT EXISTS(SELECT 1 FROM public.funding_requests f JOIN public.listing_shareholder_approvals s ON s.listing_version_id=f.listing_version_id WHERE f.id=NEW.funding_request_id AND f.listing_id=NEW.listing_id AND f.listing_version_id=NEW.listing_version_id AND f.amount_cents=NEW.amount_cents AND f.status='approved' AND s.approved_by=NEW.created_by AND public.shareholder_waiver_request_valid(f.listing_id,f.listing_version_id,f.approval_request_id,f.amount_cents,f.requested_by)) OR EXISTS(SELECT 1 FROM public.contributions WHERE listing_id=NEW.listing_id) THEN RAISE EXCEPTION 'approved exact waiver funding required'; END IF;
 ELSE
 IF EXISTS(SELECT 1 FROM public.listing_shareholder_approvals WHERE listing_version_id=NEW.listing_version_id) AND NOT public.shareholder_funding_enabled() THEN RAISE EXCEPTION 'shareholder_policy_not_activated'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.funding_requests f JOIN public.approval_requests r ON r.id=f.approval_request_id WHERE f.id=NEW.funding_request_id AND f.listing_id=NEW.listing_id AND f.listing_version_id=NEW.listing_version_id AND f.amount_cents=NEW.amount_cents AND f.status='approved' AND f.request_type='overdue_fill' AND r.status='approved') OR NOT treasury_staff(NEW.created_by) THEN RAISE EXCEPTION 'approved treasury request required'; END IF;
 PERFORM treasury_validate_overdue(NEW.listing_id,NEW.listing_version_id,NEW.amount_cents);
 END IF;
 END IF;
 SELECT id INTO w FROM public.ledger_accounts WHERE kind='treasury';
 SELECT id INTO esc FROM public.ledger_accounts WHERE kind='escrow' AND listing_id=NEW.listing_id;
 IF w IS NULL OR esc IS NULL OR w IS DISTINCT FROM NEW.source_account_id OR NOT EXISTS(SELECT 1 FROM public.ledger_transactions t WHERE t.id=NEW.ledger_transaction_id AND t.status='posted' AND t.kind='listing_treasury_funding' AND t.reference=NEW.funding_request_id::text AND t.created_by=NEW.created_by AND t.reverses_transaction_id IS NULL) OR (SELECT count(*) FROM public.ledger_entries WHERE transaction_id=NEW.ledger_transaction_id)<>2 OR NOT EXISTS(SELECT 1 FROM public.ledger_entries WHERE transaction_id=NEW.ledger_transaction_id AND account_id=w AND amount_cents=-NEW.amount_cents) OR NOT EXISTS(SELECT 1 FROM public.ledger_entries WHERE transaction_id=NEW.ledger_transaction_id AND account_id=esc AND amount_cents=NEW.amount_cents) THEN RAISE EXCEPTION 'treasury journal mismatch'; END IF;
 RETURN NEW;
 END IF;
 IF NEW.source NOT IN ('manager','investor') THEN RAISE EXCEPTION 'invalid funding source'; END IF;
 SELECT * INTO l FROM public.listings WHERE id=NEW.listing_id FOR UPDATE;
 SELECT * INTO v FROM public.listing_versions WHERE id=l.approved_version_id;
 IF v.id IS DISTINCT FROM NEW.listing_version_id THEN RAISE EXCEPTION 'approved version mismatch'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.financial_rule_versions WHERE id=v.financial_rule_version_id AND status='approved' AND effective_from<=now() AND (effective_to IS NULL OR effective_to>now())) THEN RAISE EXCEPTION 'effective financial rules required'; END IF;
 SELECT id INTO w FROM public.ledger_accounts WHERE kind='wallet' AND party_id=NEW.party_id;
 SELECT id INTO esc FROM public.ledger_accounts WHERE kind='escrow' AND listing_id=l.id;
 IF w IS NULL OR esc IS NULL OR w IS DISTINCT FROM NEW.source_account_id THEN RAISE EXCEPTION 'funding account mismatch'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.parties p JOIN public.users u ON u.id=p.user_id JOIN public.party_roles pr ON pr.party_id=p.id AND pr.role_code=NEW.source AND pr.status='active' WHERE p.id=NEW.party_id AND (u.id=NEW.created_by OR (NEW.source='investor' AND public.staff_investment_authorizes(NEW.party_id,NEW.listing_id,NEW.listing_version_id,NEW.amount_cents,NEW.created_by,NEW.ledger_transaction_id))) AND u.status='active' AND p.status='active' AND p.kyc_status='approved' AND NOT EXISTS(SELECT 1 FROM public.party_restrictions x WHERE x.party_id=p.id AND x.restriction_type IN ('wallet_hold','account_suspension','investment_block','listing_block') AND effective_from<=now() AND (effective_to IS NULL OR effective_to>now()) AND released_at IS NULL) AND NOT EXISTS(SELECT 1 FROM public.country_restrictions cr WHERE cr.country_id=p.residence_country_id AND cr.restriction_type IN ('investment','all') AND cr.effective_from<=now() AND (cr.effective_to IS NULL OR cr.effective_to>now()) AND cr.revoked_at IS NULL)) THEN RAISE EXCEPTION 'funding party not eligible'; END IF;
 IF EXISTS(SELECT 1 FROM public.listing_deposit_waivers WHERE listing_version_id=v.id) OR EXISTS(SELECT 1 FROM public.listing_parties WHERE listing_version_id=v.id AND is_shareholder) THEN RAISE EXCEPTION 'shareholder or waiver funding disabled'; END IF;
 IF EXISTS(SELECT 1 FROM public.listing_shareholder_approvals s WHERE s.listing_version_id=v.id AND (NOT public.shareholder_funding_enabled() OR (NEW.source='manager' AND s.waiver_authorized_by IS NOT NULL))) THEN RAISE EXCEPTION 'shareholder funding unavailable'; END IF;
 SELECT coalesce(sum(amount_cents),0) INTO raised FROM public.contributions WHERE listing_id=l.id;
 remaining:=v.funding_target_cents-raised;
 IF NEW.source='manager' THEN
   due:=ceil(v.funding_target_cents::numeric*v.manager_capital_pct/100);
   IF l.status<>'approved' OR l.manager_party_id<>NEW.party_id OR raised<>0 OR NEW.amount_cents<>due THEN RAISE EXCEPTION 'invalid manager deposit'; END IF;
 ELSE
   IF l.status<>'live' OR l.manager_party_id=NEW.party_id OR NEW.amount_cents>remaining OR (NEW.amount_cents<v.minimum_investment_cents AND NEW.amount_cents<>remaining) THEN RAISE EXCEPTION 'invalid investor contribution'; END IF;
 END IF;
 IF NOT EXISTS(SELECT 1 FROM public.ledger_transactions t WHERE t.id=NEW.ledger_transaction_id AND t.status='posted' AND t.kind='listing_'||NEW.source||'_funding' AND t.reference=l.id::text AND t.created_by=NEW.created_by AND t.reverses_transaction_id IS NULL) OR (SELECT count(*) FROM public.ledger_entries WHERE transaction_id=NEW.ledger_transaction_id)<>2 OR NOT EXISTS(SELECT 1 FROM public.ledger_entries WHERE transaction_id=NEW.ledger_transaction_id AND account_id=w AND amount_cents=-NEW.amount_cents) OR NOT EXISTS(SELECT 1 FROM public.ledger_entries WHERE transaction_id=NEW.ledger_transaction_id AND account_id=esc AND amount_cents=NEW.amount_cents) THEN RAISE EXCEPTION 'contribution journal mismatch'; END IF;
 RETURN NEW;
END $function$;
COMMIT;
