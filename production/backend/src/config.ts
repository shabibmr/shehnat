export interface Config {databaseUrl:string;issuer:string;audience:string;jwksUrl:string;port:number;swagger:boolean;requireStaffMfa?:boolean}
export function config(env=process.env):Config {
 const required=(k:string)=>{const v=env[k];if(!v)throw Error('Missing '+k);return v};
 const issuer=required('OIDC_ISSUER'),jwksUrl=required('OIDC_JWKS_URL');
 for(const url of [issuer,jwksUrl])if(new URL(url).protocol!=='https:')throw Error('OIDC requires HTTPS');
 const port=Number(env.PORT??8080);if(!Number.isInteger(port)||port<1||port>65535)throw Error('Invalid port');
 const production=env.NODE_ENV==='production';
 const staging=env.SHEHNAT_RUNTIME_ENV==='staging';
 if(env.SHEHNAT_RUNTIME_ENV!==undefined&&!['production','staging'].includes(env.SHEHNAT_RUNTIME_ENV))throw Error('Invalid SHEHNAT_RUNTIME_ENV');
 const mfa=env.REQUIRE_STAFF_MFA??(production||env.SHEHNAT_RUNTIME_ENV!==undefined?'true':'false');
 if(!['true','false'].includes(mfa))throw Error('Invalid REQUIRE_STAFF_MFA');
 if((production||env.SHEHNAT_RUNTIME_ENV==='production')&&!staging&&mfa!=='true')throw Error('Production requires staff MFA');
 return {databaseUrl:required('DATABASE_URL'),issuer,audience:required('OIDC_AUDIENCE'),jwksUrl,port,swagger:env.ENABLE_SWAGGER==='true',requireStaffMfa:mfa==='true'};
}

/** Production and staging require verified transport; local disposable CI may opt in. */
export function requireVerifiedDbTls(env=process.env):boolean {
 const required=env.NODE_ENV==='production'||env.SHEHNAT_RUNTIME_ENV==='production'||env.SHEHNAT_RUNTIME_ENV==='staging';
 const value=env.REQUIRE_VERIFIED_DB_TLS??(required?'true':'false');
 if(!['true','false'].includes(value))throw Error('Invalid REQUIRE_VERIFIED_DB_TLS');
 if(required&&value!=='true')throw Error('Verified database TLS is required');
 return value==='true';
}
