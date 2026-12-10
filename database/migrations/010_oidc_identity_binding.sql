BEGIN;
ALTER TABLE public.users ADD COLUMN oidc_issuer text;
ALTER TABLE public.users ADD COLUMN oidc_subject text;
ALTER TABLE public.users ADD CONSTRAINT oidc_pair CHECK ((oidc_issuer IS NULL)=(oidc_subject IS NULL));
ALTER TABLE public.users ADD CONSTRAINT oidc_identity_unique UNIQUE(oidc_issuer,oidc_subject);
COMMIT;
