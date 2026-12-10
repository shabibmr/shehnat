import test from 'node:test';
import assert from 'node:assert/strict';
import {Pool} from 'pg';
import {assertRestrictedRuntime} from '../dist/db.js';
import {buildApp} from '../dist/app.js';
const url=process.env.RESTRICTED_ONBOARDING_DATABASE_URL;
test('actual non-owner login: startup guard, IAM and denied direct mutations',{skip:!url},async()=>{
 const pool=new Pool({connectionString:url});
 const cfg={databaseUrl:url,issuer:'https://restricted-ci.invalid/',audience:'ci',jwksUrl:'https://restricted-ci.invalid/jwks',port:8080,swagger:false};
 const subject=crypto.randomUUID();
 const app=await buildApp(cfg,pool,async token=>({issuer:cfg.issuer,subject:token,email:token+'@example.invalid',emailVerified:true}));
 const headers={authorization:'Bearer '+subject};
 try{
 await assertRestrictedRuntime(pool);
 const identity=(await pool.query('SELECT current_user=session_user AS direct,current_user AS role')).rows[0];
 assert.equal(identity.direct,true);assert.equal(identity.role,'shehnat_ci_onboarding');
 const r=await app.inject({method:'POST',url:'/api/v1/auth/register',headers,payload:{firstName:'CI',displayName:'CI'}});
 assert.equal(r.statusCode,201,r.body);
 const me=await app.inject({url:'/api/v1/me',headers});assert.equal(me.statusCode,200,me.body);assert.equal(me.json().partyId,r.json().partyId);
 const p=await app.inject({url:'/api/v1/me/party',headers});assert.equal(p.statusCode,200,p.body);
 const patch=await app.inject({method:'PATCH',url:'/api/v1/me/party',headers,payload:{displayName:'Updated',version:p.json().version}});assert.equal(patch.statusCode,200,patch.body);
 const a=await app.inject({method:'POST',url:'/api/v1/me/applications',headers,payload:{applicationType:'identity_kyc'}});assert.equal(a.statusCode,201,a.body);
 assert.equal((await app.inject({url:'/api/v1/me/applications',headers})).statusCode,200);
 assert.equal((await app.inject({url:'/api/v1/me/documents',headers})).statusCode,200);
 assert.equal((await app.inject({url:'/api/v1/staff/approvals',headers})).statusCode,403);
 for(const q of ["UPDATE public.parties SET display_name='forbidden' WHERE false","SELECT password_hash FROM public.users LIMIT 0","UPDATE public.ledger_entries SET id=id WHERE false","SELECT public.ledger_post(NULL,NULL,NULL,NULL,NULL,NULL,NULL)"]){
 await assert.rejects(pool.query(q),e=>e.code==='42501');
 }
 }finally{await app.close();await pool.end()}
});
