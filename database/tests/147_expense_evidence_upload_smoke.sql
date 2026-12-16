-- Only an active manager can upload expense evidence, and it satisfies the expense check.
BEGIN;
DO $$
DECLARE u uuid; pid uuid; r jsonb;
BEGIN
 r:=public.iam_register_customer('https://smoke.invalid/','expense-evidence','expense-evidence@example.invalid','Smoke','Smoke');
 u:=(r->>'userId')::uuid; pid:=(r->>'partyId')::uuid;
 BEGIN
  PERFORM public.kyc_upload_evidence(u,'expense_evidence','e.pdf','application/pdf',10,repeat('a',64),'k1','key');
  RAISE EXCEPTION 'non-manager upload was accepted';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 INSERT INTO public.party_roles(party_id,role_code,status,approved_by,approved_at) VALUES(pid,'manager','active',u,now());
 r:=public.kyc_upload_evidence(u,'expense_evidence','e.pdf','application/pdf',10,repeat('a',64),'k2','key');
 IF NOT public.expense_evidence_valid((r->>'documentVersionId')::uuid,pid) THEN RAISE EXCEPTION 'uploaded expense evidence not accepted'; END IF;
END $$;
ROLLBACK;
