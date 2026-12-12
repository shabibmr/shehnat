"""Compare restored object metadata and a synthetic wallet journal. No credentials exported."""
def business_fingerprint(connection, psql):
    query="""WITH fixture AS (
 SELECT u.id user_id,p.id party_id,a.id wallet_id,b.balance_cents FROM public.users u JOIN public.parties p ON p.user_id=u.id JOIN public.ledger_accounts a ON a.party_id=p.id AND a.kind='wallet' JOIN public.ledger_balances b ON b.account_id=a.id WHERE u.email='restore-fixture-customer@example.invalid'
 ), journal AS (
 SELECT t.id,t.kind,t.status,t.idempotency_key,coalesce(jsonb_agg(jsonb_build_object('accountId',e.account_id,'amountCents',e.amount_cents::text) ORDER BY e.account_id),'[]'::jsonb) entries
 FROM public.ledger_transactions t JOIN public.ledger_entries e ON e.transaction_id=t.id WHERE t.idempotency_key='restore-fixture-credit' GROUP BY t.id
 ) SELECT CASE WHEN (SELECT count(*) FROM fixture)=1 AND (SELECT balance_cents FROM fixture)=9007199254740993 AND (SELECT count(*) FROM journal)=1 THEN encode(sha256(convert_to(jsonb_build_object('fixture',(SELECT to_jsonb(f) FROM fixture f),'journal',(SELECT to_jsonb(j) FROM journal j))::text,'UTF8')),'hex') ELSE 'invalid' END;"""
    value=psql(connection,query).stdout.strip()
    if value=="invalid" or len(value)!=64: raise ValueError("synthetic business data invalid")
    return value

def security_fingerprint(connection, psql):
    # Same-cluster role metadata is compared, not a claim that pg_dump restores global roles.
    query="""WITH rows AS (
 SELECT 'relation:'||n.nspname||'.'||c.relname k,jsonb_build_object('owner',pg_get_userbyid(c.relowner),'rls',c.relrowsecurity,'forceRls',c.relforcerowsecurity) v
 FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname IN ('public','shehnat_migration') AND c.relkind IN ('r','p','v','m','S','f')
 UNION ALL SELECT 'routine:'||n.nspname||'.'||p.proname||'('||pg_get_function_identity_arguments(p.oid)||')',jsonb_build_object('owner',pg_get_userbyid(p.proowner),'securityDefiner',p.prosecdef,'config',p.proconfig) FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='public'
 UNION ALL SELECT 'policy:'||schemaname||'.'||tablename||'.'||policyname,to_jsonb(p) FROM pg_policies p WHERE schemaname='public'
 UNION ALL SELECT 'column:'||n.nspname||'.'||c.relname||'.'||a.attname,coalesce((SELECT jsonb_agg(jsonb_build_object('grantee',CASE WHEN x.grantee=0 THEN 'PUBLIC' ELSE pg_get_userbyid(x.grantee) END,'privilege',x.privilege_type,'grantable',x.is_grantable) ORDER BY x.grantee,x.privilege_type) FROM aclexplode(a.attacl) x),'[]'::jsonb) FROM pg_attribute a JOIN pg_class c ON c.oid=a.attrelid JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='public' AND a.attnum>0 AND NOT a.attisdropped AND a.attacl IS NOT NULL
 UNION ALL SELECT 'default_acl:'||pg_get_userbyid(d.defaclrole)||':'||coalesce(n.nspname,'global')||':'||d.defaclobjtype::text,
 coalesce((SELECT jsonb_agg(jsonb_build_object('grantee',CASE WHEN a.grantee=0 THEN 'PUBLIC' ELSE pg_get_userbyid(a.grantee) END,'grantor',pg_get_userbyid(a.grantor),'privilege',a.privilege_type,'grantable',a.is_grantable) ORDER BY CASE WHEN a.grantee=0 THEN 'PUBLIC' ELSE pg_get_userbyid(a.grantee) END,pg_get_userbyid(a.grantor),a.privilege_type,a.is_grantable) FROM aclexplode(d.defaclacl) a),'[]'::jsonb)
 FROM pg_default_acl d LEFT JOIN pg_namespace n ON n.oid=d.defaclnamespace WHERE n.nspname IN ('public','shehnat_migration') OR d.defaclnamespace=0
 UNION ALL SELECT 'role:'||rolname,jsonb_build_object('super',rolsuper,'inherit',rolinherit,'createRole',rolcreaterole,'createDb',rolcreatedb,'replication',rolreplication,'bypassRls',rolbypassrls,'login',rolcanlogin) FROM pg_roles WHERE rolname LIKE 'shehnat%'
 UNION ALL SELECT 'membership:'||r.rolname||':'||m.rolname||':'||g.rolname,jsonb_build_object('admin',a.admin_option,'inherit',a.inherit_option,'set',a.set_option) FROM pg_auth_members a JOIN pg_roles r ON r.oid=a.roleid JOIN pg_roles m ON m.oid=a.member JOIN pg_roles g ON g.oid=a.grantor WHERE r.rolname LIKE 'shehnat%' OR m.rolname LIKE 'shehnat%'
 ) SELECT encode(sha256(convert_to(coalesce(jsonb_object_agg(k,v),'{}'::jsonb)::text,'UTF8')),'hex') FROM rows;"""
    return psql(connection,query).stdout.strip()

def restricted_probe(connection, psql):
    # Real SET ROLE checks. No writes, role creation or gate changes.
    sql="""BEGIN;
SET LOCAL ROLE shehnat_financial_read;
DO $$ BEGIN
 IF (SELECT count(*) FROM public.ledger_balances)<1 THEN RAISE EXCEPTION 'financial read missing'; END IF;
 IF has_function_privilege(current_user,'public.ledger_post(text,text,jsonb,text,text,uuid,uuid)','EXECUTE') OR has_table_privilege(current_user,'public.ledger_entries','INSERT,UPDATE,DELETE,TRUNCATE') THEN RAISE EXCEPTION 'reader privileged'; END IF;
END $$;
RESET ROLE;
SET LOCAL ROLE shehnat_api_trade;
DO $$ DECLARE denied boolean; BEGIN
 IF has_function_privilege(current_user,'public.ledger_post(text,text,jsonb,text,text,uuid,uuid)','EXECUTE') OR has_table_privilege(current_user,'public.ledger_entries','INSERT,UPDATE,DELETE,TRUNCATE') THEN RAISE EXCEPTION 'API privileged'; END IF;
 denied:=false; BEGIN PERFORM payload_encrypted FROM public.payment_webhook_events LIMIT 1; EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'raw webhook payload exposed'; END IF;
 denied:=false; BEGIN PERFORM destination_snapshot_encrypted FROM public.withdrawals LIMIT 1; EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'raw withdrawal destination exposed'; END IF;
END $$;
ROLLBACK;"""
    psql(connection,sql)
