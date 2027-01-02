export interface Config {databaseUrl:string;issuer:string;audience:string;jwksUrl:string;port:number;swagger:boolean;requireStaffMfa?:boolean;requireVerifiedDbTls?:boolean;trustProxyHops?:number;staffLoginServiceAccount?:string}
export function config(env=process.env):Config {
 const required=(k:string)=>{const v=env[k];if(!v)throw Error('Missing '+k);return v};
 const issuer=required('OIDC_ISSUER'),jwksUrl=required('OIDC_JWKS_URL');
 for(const url of [issuer,jwksUrl])if(new URL(url).protocol!=='https:')throw Error('OIDC requires HTTPS');
 const port=Number(env.PORT??8080);if(!Number.isInteger(port)||port<1||port>65535)throw Error('Invalid port');
 const hops=Number(env.TRUST_PROXY_HOPS??0);if(!Number.isInteger(hops)||hops<0||hops>5)throw Error('Invalid TRUST_PROXY_HOPS');
 const production=env.NODE_ENV==='production';
 const runtime=env.SHEHNAT_RUNTIME_ENV;
 if(runtime!==undefined&&!['staging','production'].includes(runtime))throw Error('Invalid SHEHNAT_RUNTIME_ENV');
 const deployed=production||runtime!==undefined;
 // Only the documented synthetic staging identity realm may retain the explicit rollout exception.
 const stagingMfaException=runtime==='staging'&&issuer==='https://securetoken.google.com/shehnat-staging'&&env.OIDC_AUDIENCE==='shehnat-staging';
 const tls=env.REQUIRE_VERIFIED_DB_TLS??(deployed?'true':'false');
 if(!['true','false'].includes(tls)||deployed&&tls!=='true')throw Error('Invalid production database TLS policy');
 const mfa=env.REQUIRE_STAFF_MFA??(deployed?'true':'false');
 if(deployed&&!stagingMfaException&&mfa!=='true')throw Error('Production staff MFA required');if(!['true','false'].includes(mfa))throw Error('Invalid REQUIRE_STAFF_MFA');
 return {databaseUrl:required('DATABASE_URL'),issuer,audience:required('OIDC_AUDIENCE'),jwksUrl,port,swagger:env.ENABLE_SWAGGER==='true',requireStaffMfa:mfa==='true',requireVerifiedDbTls:tls==='true',trustProxyHops:hops,staffLoginServiceAccount:env.STAFF_LOGIN_SERVICE_ACCOUNT||undefined};
}
