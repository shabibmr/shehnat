"""Read-only fingerprints for representative reference rows and explicit ACLs.
Only use against isolated disposable databases. No customer records exported."""
from typing import Callable

def reference_fingerprint(connection, psql:Callable):
    query="""WITH rows AS (
 SELECT 'roles' name,(SELECT coalesce(jsonb_agg(to_jsonb(t) ORDER BY id),'[]'::jsonb) FROM public.roles t) data
 UNION ALL SELECT 'permissions',(SELECT coalesce(jsonb_agg(to_jsonb(t) ORDER BY id),'[]'::jsonb) FROM public.permissions t)
 UNION ALL SELECT 'role_permissions',(SELECT coalesce(jsonb_agg(to_jsonb(t) ORDER BY role_id,permission_id),'[]'::jsonb) FROM public.role_permissions t)
 UNION ALL SELECT 'countries',(SELECT coalesce(jsonb_agg(to_jsonb(t) ORDER BY id),'[]'::jsonb) FROM public.countries t)
 UNION ALL SELECT 'system_settings',(SELECT coalesce(jsonb_agg(to_jsonb(t) ORDER BY key),'[]'::jsonb) FROM public.system_settings t)
 UNION ALL SELECT 'financial_rule_versions',(SELECT coalesce(jsonb_agg(to_jsonb(t) ORDER BY id),'[]'::jsonb) FROM public.financial_rule_versions t)
 ) SELECT encode(sha256(convert_to(jsonb_object_agg(name,data)::text,'UTF8')),'hex') FROM rows;"""
    return psql(connection,query).stdout.strip()

def acl_fingerprint(connection, psql:Callable):
    # Explicit non-owner grants, including PUBLIC. Ownership equivalence is separate.
    query="""WITH grants AS (
 SELECT 'relation' kind,n.nspname schema_name,c.relname object_name,coalesce(r.rolname,'PUBLIC') grantee,a.privilege_type,a.is_grantable
 FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace CROSS JOIN LATERAL aclexplode(c.relacl) a LEFT JOIN pg_roles r ON r.oid=a.grantee
 WHERE n.nspname IN ('public','shehnat_migration') AND a.grantee<>c.relowner
 UNION ALL SELECT 'function',n.nspname,p.proname||'('||pg_get_function_identity_arguments(p.oid)||')',coalesce(r.rolname,'PUBLIC'),a.privilege_type,a.is_grantable
 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace CROSS JOIN LATERAL aclexplode(coalesce(p.proacl,acldefault('f',p.proowner))) a LEFT JOIN pg_roles r ON r.oid=a.grantee
 WHERE n.nspname IN ('public','shehnat_migration') AND a.grantee<>p.proowner
 UNION ALL SELECT 'schema',n.nspname,n.nspname,coalesce(r.rolname,'PUBLIC'),a.privilege_type,a.is_grantable
 FROM pg_namespace n CROSS JOIN LATERAL aclexplode(n.nspacl) a LEFT JOIN pg_roles r ON r.oid=a.grantee
 WHERE n.nspname IN ('public','shehnat_migration') AND a.grantee<>n.nspowner
 ) SELECT encode(sha256(convert_to(coalesce(jsonb_agg(to_jsonb(g) ORDER BY kind,schema_name,object_name,grantee,privilege_type,is_grantable),'[]'::jsonb)::text,'UTF8')),'hex') FROM grants g;"""
    return psql(connection,query).stdout.strip()
