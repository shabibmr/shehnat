import test from 'node:test';import assert from 'node:assert/strict';import {randomUUID,createHash} from 'node:crypto';import {Pool} from 'pg';import {buildApp} from '../dist/app.js';import {assertRestrictedRuntime} from '../dist/db.js';
const runtimeUrl=process.env.RESTRICTED_ONBOARDING_DATABASE_URL,ownerUrl=process.env.DATABASE_URL;
test('restricted legal and comment HTTP: digest binding, concurrent replay, isolation, pagination and denied raw writes',{skip:!runtimeUrl||!ownerUrl},async()=>{
 const owner=new Pool({connectionString:ownerUrl}),runtime=new Pool({connectionString:runtimeUrl});
 const cfg={databaseUrl:runtimeUrl,issuer:'https://common-services-ci.invalid/',audience:'ci',jwksUrl:'https://common-services-ci.invalid/jwks',port:8080,swagger:false};
 const app=await buildApp(cfg,runtime,async token=>({issuer:cfg.issuer,subject:token,email:token+'@example.invalid',emailVerified:true}));
 const token=randomUUID(),other=randomUUID(),code='synthetic-'+randomUUID(),body='Disposable CI legal content only',hash=createHash('sha256').update(body).digest('hex');
 const headers={authorization:'Bearer '+token},foreign={authorization:'Bearer '+other};
 const request=async args=>{const r=await app.inject(args);return r};
 try{
  await assertRestrictedRuntime(runtime);
  for(const h of [headers,foreign]){const reg=await request({method:'POST',url:'/api/v1/auth/register',headers:h,payload:{firstName:'CI',displayName:'CI Common'}});assert.equal(reg.statusCode,201,reg.body)}
  const u=(await owner.query('SELECT id FROM users WHERE oidc_issuer=$1 AND oidc_subject=$2',[cfg.issuer,token])).rows[0].id;
  const staff=(await owner.query("INSERT INTO users(email,password_hash,account_type,status) VALUES($1,'!synthetic','staff','active') RETURNING id",[randomUUID()+'@example.invalid'])).rows[0].id;
  await owner.query("INSERT INTO user_roles(user_id,role_id) SELECT $1,id FROM roles WHERE code='owner'",[staff]);
  const draft=(await owner.query("SELECT public.legal_admin_command($1,'legal.draft',$2::jsonb,$3,$4) result",[staff,JSON.stringify({code,locale:'en',title:'Synthetic',body}),randomUUID(),randomUUID()])).rows[0].result;
  await owner.query("SELECT public.legal_admin_command($1,'legal.publish',$2::jsonb,$3,$4)",[staff,JSON.stringify({documentId:draft.id,contentHash:hash}),randomUUID(),randomUUID()]);
  const effective=await request({url:'/api/v1/legal/'+code+'?locale=en'});assert.equal(effective.statusCode,200,effective.body);assert.equal(effective.json().contentHash,hash);assert.equal(effective.headers['cache-control'],'no-store');
  assert.equal((await request({url:'/api/v1/me/consents'})).statusCode,401);
  const before=await request({url:'/api/v1/me/consents/'+code+'?locale=en',headers});assert.equal(before.statusCode,200,before.body);assert.equal(before.json().accepted,false);
  const consent={method:'POST',url:'/api/v1/me/consents',headers:{...headers,'idempotency-key':randomUUID()},payload:{legalDocumentId:draft.id,contentHash:hash}};
  const [first,replay]=await Promise.all([request(consent),request(consent)]);assert.equal(first.statusCode,200,first.body);assert.equal(replay.statusCode,200,replay.body);assert.deepEqual(first.json(),replay.json());
  const conflict=await request({...consent,payload:{legalDocumentId:draft.id,contentHash:'a'.repeat(64)}});assert.equal(conflict.statusCode,409,conflict.body);
  const mine=await request({url:'/api/v1/me/consents/'+code+'?locale=en',headers});assert.equal(mine.statusCode,200,mine.body);assert.equal(mine.json().accepted,true);
  const theirs=await request({url:'/api/v1/me/consents/'+code+'?locale=en',headers:foreign});assert.equal(theirs.statusCode,200,theirs.body);assert.equal(theirs.json().accepted,false);
  assert.equal((await owner.query('SELECT count(*)::int n FROM user_consents WHERE user_id=$1 AND legal_document_id=$2',[u,draft.id])).rows[0].n,1);
  const created=await request({method:'POST',url:'/api/v1/me/applications',headers,payload:{applicationType:'identity_kyc'}});assert.equal(created.statusCode,201,created.body);
  const aid=(await owner.query("SELECT a.id FROM applications a JOIN parties p ON p.id=a.party_id WHERE p.user_id=$1 AND a.application_type='identity_kyc'",[u])).rows[0].id;
  const url='/api/v1/applications/'+aid+'/comments';
  const comment={method:'POST',url,headers:{...headers,'idempotency-key':randomUUID()},payload:{body:'First participant message',visibility:'participant'}};
  const [a,b]=await Promise.all([request(comment),request(comment)]);assert.equal(a.statusCode,200,a.body);assert.equal(b.statusCode,200,b.body);assert.deepEqual(a.json(),b.json());
  const next=await request({...comment,headers:{...headers,'idempotency-key':randomUUID()},payload:{body:'Second participant message',visibility:'participant'}});assert.equal(next.statusCode,200,next.body);
  await owner.query("INSERT INTO comments(application_id,author_id,visibility,body) VALUES($1,$2,'internal','private synthetic note')",[aid,staff]);
  const page=await request({url:url+'?limit=1',headers});assert.equal(page.statusCode,200,page.body);assert.equal(page.headers['cache-control'],'no-store');assert.equal(page.json().items.length,1);assert.ok(page.json().nextBefore);
  const second=await request({url:url+'?limit=1&before='+page.json().nextBefore,headers});assert.equal(second.statusCode,200,second.body);assert.equal(second.json().items.length,1);assert.equal(second.json().nextBefore,null);
  assert.deepEqual(new Set([page.json().items[0].body,second.json().items[0].body]),new Set(['First participant message','Second participant message']));
  for(const item of [page.json().items[0],second.json().items[0]]){assert.equal(item.visibility,'participant');assert.equal(item.authoredByMe,true);assert.equal(Object.hasOwn(item,'authorId'),false)}
  assert.equal((await request({url,headers:foreign})).statusCode,404);
  assert.equal((await request({...comment,headers:{...foreign,'idempotency-key':randomUUID()}})).statusCode,404);
  assert.equal((await request({url:url+'?limit=51',headers})).statusCode,400);
  for(const sql of ["UPDATE public.user_consents SET request_id=request_id WHERE false","UPDATE public.comments SET body=body WHERE false","SELECT public.legal_admin_command(NULL,NULL,NULL,NULL,NULL)"]){await assert.rejects(runtime.query(sql),e=>e.code==='42501')}
 }finally{await app.close();await runtime.end();await owner.end()}
});
