export interface Config {databaseUrl:string;issuer:string;audience:string;jwksUrl:string;port:number;swagger:boolean;requireStaffMfa?:boolean;requireVerifiedDbTls?:boolean}
export function config(env=process.env):Config {
 const required=(k:string)=>{const v=env[k];if(!v)throw Error('Missing '+k);return v};
 const issuer=required('OIDC_ISSUER'),jwksUrl=required('OIDC_JWKS_URL');
 for(const url of [issuer,jwksUrl])if(new URL(url).protocol!=='https:')throw Error('OIDC requires HTTPS');
 const port=Number(env.PORT??8080);if(!Number.isInteger(port)||port<1||port>65535)throw Error('Invalid port');
 const production=env.NODE_ENV==='production';
 const tls=env.REQUIRE_VERIFIED_DB_TLS??(production?'true':'false');
 if(!['true','false'].includes(tls)||production&&tls!=='true')throw Error('Invalid production database TLS policy');
 const mfa=env.REQUIRE_STAFF_MFA??(production?'true':'false');
 if(production&&mfa!=='true')throw Error('Production staff MFA required');if(!['true','false'].includes(mfa))throw Error('Invalid REQUIRE_STAFF_MFA');
 return {databaseUrl:required('DATABASE_URL'),issuer,audience:required('OIDC_AUDIENCE'),jwksUrl,port,swagger:env.ENABLE_SWAGGER==='true',requireStaffMfa:mfa==='true',requireVerifiedDbTls:tls==='true'};
}
