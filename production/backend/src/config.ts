export interface Config {databaseUrl:string;issuer:string;audience:string;jwksUrl:string;port:number;swagger:boolean;requireStaffMfa?:boolean}
export function config(env=process.env):Config {
 const required=(k:string)=>{const v=env[k];if(!v)throw Error('Missing '+k);return v};
 const issuer=required('OIDC_ISSUER'),jwksUrl=required('OIDC_JWKS_URL');
 for(const url of [issuer,jwksUrl])if(new URL(url).protocol!=='https:')throw Error('OIDC requires HTTPS');
 const port=Number(env.PORT??8080);if(!Number.isInteger(port)||port<1||port>65535)throw Error('Invalid port');
 const mfa=env.REQUIRE_STAFF_MFA??'false';if(!['true','false'].includes(mfa))throw Error('Invalid REQUIRE_STAFF_MFA');
 return {databaseUrl:required('DATABASE_URL'),issuer,audience:required('OIDC_AUDIENCE'),jwksUrl,port,swagger:env.ENABLE_SWAGGER==='true',requireStaffMfa:mfa==='true'};
}
