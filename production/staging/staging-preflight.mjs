// Never print environment values: the database URL includes credentials.
export const PROJECT='shehnat-staging';
export const DB_REF='txrbbjsksexhoyqcmjsp';
export const ORIGIN='https://staging.algoray.tech';
export function validateStaging(env){
 const fail=(name)=>{throw Error('Invalid staging configuration: '+name)};
 if(env.FIREBASE_PROJECT_ID!==PROJECT||env.OIDC_AUDIENCE!==PROJECT||env.OIDC_ISSUER!=='https://securetoken.google.com/'+PROJECT)fail('Firebase project/issuer/audience');
 if(env.OIDC_JWKS_URL!=='https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com')fail('OIDC JWKS');
 if(!['true','false'].includes(env.REQUIRE_STAFF_MFA))fail('explicit REQUIRE_STAFF_MFA');
 let db;try{db=new URL(env.DATABASE_URL)}catch{fail('DATABASE_URL')}
 if(!['postgres:','postgresql:'].includes(db.protocol)||!['shehnat.'+DB_REF,'shehnat_api.'+DB_REF].includes(db.username)||!db.password||!db.hostname.endsWith('.pooler.supabase.com')||db.port!=='5432'||db.pathname!=='/postgres'||db.hash||db.search!=='?sslmode=verify-full')fail('staging restricted session pooler with verify-full');
 if(!/^[a-f0-9]{64}$/i.test(env.KYC_ENCRYPTION_KEY_HEX??''))fail('KYC encryption key');
 return {mfaEnforced:env.REQUIRE_STAFF_MFA==='true'};
}
import {pathToFileURL} from 'node:url';
if(process.argv[1]&&import.meta.url===pathToFileURL(process.argv[1]).href){
 try{const result=validateStaging(process.env);console.log('Staging preflight passed; staff MFA enforcement '+(result.mfaEnforced?'enabled':'explicitly disabled (rollout only)'))}
 catch(e){console.error(e.message);process.exitCode=1}
}
