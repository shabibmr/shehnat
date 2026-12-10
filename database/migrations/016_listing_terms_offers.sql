BEGIN;
SET LOCAL search_path=public,pg_catalog;
-- Append-only offer and response records; no financial posting or approval authority.
CREATE TABLE listing_terms_offers (
 id uuid PRIMARY KEY DEFAULT uuidv7(),
 approval_request_id uuid NOT NULL UNIQUE REFERENCES approval_requests(id),
 listing_version_id uuid NOT NULL REFERENCES listing_versions(id),
 proposed_by uuid NOT NULL REFERENCES users(id),
 manager_capital_pct numeric(7,4) NOT NULL CHECK(manager_capital_pct BETWEEN 20 AND 90),
 investor_profit_pct numeric(7,4) NOT NULL CHECK(investor_profit_pct BETWEEN 40 AND 95),
 minimum_investment_cents bigint NOT NULL CHECK(minimum_investment_cents>0),
 reason text NOT NULL CHECK(length(btrim(reason)) BETWEEN 1 AND 1000),
 created_at timestamptz NOT NULL DEFAULT now(),
 expires_at timestamptz NOT NULL CHECK(expires_at>created_at)
);
CREATE TABLE listing_terms_responses (
 offer_id uuid PRIMARY KEY REFERENCES listing_terms_offers(id),
 actor_id uuid NOT NULL REFERENCES users(id),
 decision text NOT NULL CHECK(decision IN ('accept','decline')),
 accepted_version_id uuid UNIQUE REFERENCES listing_versions(id),
 created_at timestamptz NOT NULL DEFAULT now(),
 CHECK((decision='accept')=(accepted_version_id IS NOT NULL))
);
CREATE TRIGGER immutable_listing_terms_offers BEFORE UPDATE OR DELETE ON listing_terms_offers FOR EACH ROW EXECUTE FUNCTION common_reject_mutation();
CREATE TRIGGER immutable_listing_terms_responses BEFORE UPDATE OR DELETE ON listing_terms_responses FOR EACH ROW EXECUTE FUNCTION common_reject_mutation();
CREATE FUNCTION guard_listing_terms_offer() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE r record;
BEGIN
 SELECT a.status,a.requested_by,a.assigned_to,a.current_step_id,s.allow_owner_override,v.funding_target_cents,l.status listing_status,l.current_revision,v.revision,sub.listing_version_id INTO r
 FROM approval_requests a JOIN approval_subjects sub ON sub.id=a.subject_id JOIN listing_versions v ON v.id=sub.listing_version_id JOIN listings l ON l.id=v.listing_id JOIN approval_workflow_steps s ON s.id=a.current_step_id
 WHERE a.id=NEW.approval_request_id AND a.subject_type='listing_review' FOR UPDATE OF a,l;
 IF NOT FOUND OR r.status<>'pending' OR r.listing_status<>'in_review' OR r.current_revision<>r.revision OR r.listing_version_id<>NEW.listing_version_id OR NEW.proposed_by=r.requested_by OR NOT common_can_review(NEW.proposed_by,r.current_step_id) OR (r.assigned_to IS DISTINCT FROM NEW.proposed_by AND NOT (common_is_owner(NEW.proposed_by) AND r.allow_owner_override)) OR NEW.minimum_investment_cents>r.funding_target_cents THEN RAISE EXCEPTION 'invalid listing terms offer'; END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER guard_listing_terms_offer BEFORE INSERT ON listing_terms_offers FOR EACH ROW EXECUTE FUNCTION guard_listing_terms_offer();
CREATE FUNCTION guard_listing_terms_response() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE r record; v listing_versions%ROWTYPE;
BEGIN
 SELECT o.*,l.id listing_id,l.status listing_status,l.current_revision,p.user_id,p.status party_status,p.kyc_status,a.status review_status,lv.revision original_revision INTO r
 FROM listing_terms_offers o JOIN listing_versions lv ON lv.id=o.listing_version_id JOIN listings l ON l.id=lv.listing_id JOIN parties p ON p.id=l.manager_party_id JOIN approval_requests a ON a.id=o.approval_request_id WHERE o.id=NEW.offer_id FOR UPDATE OF l;
 IF NOT FOUND OR r.user_id IS DISTINCT FROM NEW.actor_id OR r.party_status<>'active' OR r.kyc_status<>'approved' OR r.review_status<>'returned' OR r.expires_at<=now() OR NOT EXISTS(SELECT 1 FROM users WHERE id=NEW.actor_id AND status='active') THEN RAISE EXCEPTION 'invalid terms response'; END IF;
 IF NEW.decision='accept' THEN
 SELECT * INTO v FROM listing_versions WHERE id=NEW.accepted_version_id;
 IF NOT FOUND OR r.listing_status<>'draft' OR v.listing_id<>r.listing_id OR v.revision<>r.original_revision+1 OR v.revision<>r.current_revision OR v.created_by<>NEW.actor_id OR v.manager_capital_pct<>r.manager_capital_pct OR v.investor_profit_pct<>r.investor_profit_pct OR v.minimum_investment_cents<>r.minimum_investment_cents THEN RAISE EXCEPTION 'accepted terms mismatch'; END IF;
 ELSE
 IF r.listing_status<>'rejected' OR r.current_revision<>r.original_revision THEN RAISE EXCEPTION 'stale terms response'; END IF;
 END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER guard_listing_terms_response BEFORE INSERT ON listing_terms_responses FOR EACH ROW EXECUTE FUNCTION guard_listing_terms_response();
COMMIT;
