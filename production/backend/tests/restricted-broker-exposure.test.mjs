import test from 'node:test';
import assert from 'node:assert/strict';
import {randomUUID} from 'node:crypto';
import {Pool} from 'pg';
import {buildApp} from '../dist/app.js';
import {assertRestrictedRuntime} from '../dist/db.js';

const runtimeUrl=process.env.RESTRICTED_ONBOARDING_DATABASE_URL;
const ownerUrl=process.env.DATABASE_URL;
test('restricted Broker exposure: independent owner race, exact cents, audit history and authorization',
 {skip:!runtimeUrl||!ownerUrl},async()=>{
  const runtimeAddress=new URL(runtimeUrl),ownerAddress=new URL(ownerUrl);
  for(const u of [runtimeAddress,ownerAddress]){
   assert.ok(['127.0.0.1','localhost','[::1]'].includes(u.hostname));
   assert.ok(['/shehnat_ci','/adm006_validation'].includes(u.pathname));
  }
  assert.equal(runtimeAddress.host,ownerAddress.host);
  assert.equal(runtimeAddress.pathname,ownerAddress.pathname);
  assert.equal(runtimeAddress.username,'shehnat_ci_onboarding');
  const owner=new Pool({connectionString:ownerUrl}),runtime=new Pool({connectionString:runtimeUrl});
  const issuer='https://broker-exposure-ci.invalid/';
  const config={databaseUrl:runtimeUrl,issuer,audience:'ci',jwksUrl:issuer+'jwks',port:8080,swagger:false};
  const actors={};
  let app;
  try{
   await assertRestrictedRuntime(runtime);
   for(const [key,role] of [['first','owner'],['second','owner'],['reviewer','reviewer'],['finance','finance'],['operations','operations'],['customer','customer']]){
    const token=randomUUID();
    const {rows:[u]}=await owner.query("INSERT INTO users(email,password_hash,account_type,status,oidc_issuer,oidc_subject) VALUES($1,'!ci',$2,'active',$3,$4) RETURNING id",[token+'@example.invalid',role==='customer'?'customer':'staff',issuer,token]);
    const grant=await owner.query('INSERT INTO user_roles(user_id,role_id) SELECT $1,id FROM roles WHERE code=$2',[u.id,role]);
    assert.equal(grant.rowCount,1);
    actors[key]={id:u.id,token};
   }
   const seed=async(source,limit,reason)=>{
    const token=randomUUID();
    const {rows:[u]}=await owner.query("INSERT INTO users(email,password_hash,account_type,status) VALUES($1,'!ci','customer','active') RETURNING id",[token+'@example.invalid']);
    const {rows:[{id:country}]}=await owner.query("SELECT id FROM countries WHERE iso2='IN'");
    const {rows:[p]}=await owner.query("INSERT INTO parties(user_id,party_number,first_name,display_name,date_of_birth,nationality_id,residence_country_id,status,kyc_status,kyc_verified_at) VALUES($1,$2,'Test','Synthetic broker','1990-01-01',$3,$3,'active','approved',now()) RETURNING id",[u.id,token.slice(0,30),country]);
    const {rows:[profile]}=await owner.query('INSERT INTO manager_profiles(party_id,registration_country_id,exposure_limit,approved_at) VALUES($1,$2,$3,now()) RETURNING id,version',[p.id,country,limit]);
    const {rows:[role]}=await owner.query("INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at) VALUES($1,'manager','active',$2,now()) RETURNING version",[p.id,actors.first.id]);
    const {rows:[a]}=await owner.query("INSERT INTO applications(application_number,party_id,application_type,status,current_revision,approved_at) VALUES($1,$2,'manager_registration','approved',1,now()) RETURNING id",[randomUUID().slice(0,30),p.id]);
    // Fixture supplies the exact persisted approval event shape, not a new approval policy.
    const {rows:[event]}=await owner.query("INSERT INTO audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES($1,'user','manager.approved','application',$2,$3::jsonb) RETURNING id",[actors.first.id,a.id,JSON.stringify({exposureLimitCents:limit,exposureSource:source,overrideReason:reason})]);
    return {id:p.id,profile:profile.id,profileVersion:profile.version,roleVersion:role.version,event:event.id};
   };
   const initial='999999999999999999';
   const target=await seed('owner_override',initial,'Synthetic approved override');
   const other=await seed('default','50000000',null);
   const state=async()=> (await owner.query("SELECT jsonb_build_object('accounts',(SELECT count(*) FROM ledger_accounts),'balances',(SELECT coalesce(jsonb_agg(to_jsonb(b) ORDER BY account_id),'[]'::jsonb) FROM ledger_balances b),'transactions',(SELECT count(*) FROM ledger_transactions),'entries',(SELECT count(*) FROM ledger_entries),'listings',(SELECT count(*) FROM listings)) AS snapshot")).rows[0].snapshot;
   const before=await state();
   app=await buildApp(config,runtime,async token=>({issuer,subject:token,email:token+'@example.invalid',emailVerified:true,requireStaffMfa:true,secondFactor:'totp'}));
   const call=(who,url,method='GET',payload)=>app.inject({method,url,remoteAddress:'127.0.0.'+(10+Object.keys(actors).indexOf(who)),headers:{authorization:'Bearer '+actors[who].token},...(payload?{payload}:{})});
   const check=async(who,url,status,method='GET',payload,code)=>{
    const response=await call(who,url,method,payload);
    assert.equal(response.statusCode,status,response.body);
    if(code)assert.equal(response.json().code,code);
    return response;
   };
   const root='/api/v1/staff/deal-brokers/'+target.id;
   const history=root+'/exposure-history';
   const body={profileVersion:target.profileVersion,roleVersion:target.roleVersion,exposureLimitCents:'999999999999999998',reason:'Synthetic concurrent amendment A'};
   for(const who of ['reviewer','finance','operations','customer']){
    const code=who==='customer'?'staff_required':'forbidden';
    await check(who,history,403,'GET',undefined,code);
    await check(who,root+'/exposure',403,'PATCH',body,code);
   }
   const initialHistory=(await check('first',history,200)).json();
   assert.equal(initialHistory.items.length,1);
   assert.equal(initialHistory.items[0].id,target.event);
   assert.equal(initialHistory.items[0].exposure_source,'owner_override');
   assert.equal(initialHistory.items[0].reason,'Synthetic approved override');
   const payloads=[body,{...body,exposureLimitCents:'999999999999999997',reason:'Synthetic concurrent amendment B'}];
   const who=['first','second'];
   const race=await Promise.all(who.map((key,i)=>call(key,root+'/exposure','PATCH',payloads[i])));
   assert.deepEqual(race.map(x=>x.statusCode).sort(),[200,409],race.map(x=>x.body).join('\n'));
   const win=race.findIndex(x=>x.statusCode===200),winner=payloads[win],receipt=race[win];
   assert.equal(race[1-win].json().code,'stale_version');
   assert.equal(receipt.headers['cache-control'],'no-store');
   assert.deepEqual(receipt.json(),{partyId:target.id,exposureLimitCents:winner.exposureLimitCents,profileVersion:target.profileVersion+1,roleVersion:target.roleVersion});
   await check(who[win],root+'/exposure',409,'PATCH',winner,'stale_version');
   const {rows:[persisted]}=await owner.query('SELECT exposure_limit::text AS limit,version FROM manager_profiles WHERE id=$1',[target.profile]);
   assert.deepEqual(persisted,{limit:winner.exposureLimitCents,version:target.profileVersion+1});
   const {rows:audit}=await owner.query("SELECT actor_id,details FROM audit_logs WHERE entity_id=$1 AND action='manager.exposure.update'",[target.profile]);
   assert.equal(audit.length,1);
   assert.equal(audit[0].actor_id,actors[who[win]].id);
   assert.deepEqual(audit[0].details,{partyId:target.id,previousCents:initial,newCents:winner.exposureLimitCents,profileVersion:target.profileVersion+1,roleVersion:target.roleVersion,reason:winner.reason});
   const first=await check('first',history+'?limit=1',200);
   assert.equal(first.headers['cache-control'],'no-store');
   const a=first.json();assert.equal(a.items.length,1);assert.equal(a.hasMore,true);assert.equal(a.nextCursor,a.items[0].id);
   const b=(await check('first',history+'?limit=1&cursor='+a.nextCursor,200)).json();
   assert.equal(b.items.length,1);assert.equal(b.hasMore,false);assert.equal(b.nextCursor,null);
   const events=[...a.items,...b.items];
   assert.equal(new Set(events.map(e=>e.id)).size,2);
   assert.deepEqual(events.find(e=>e.kind==='initial_approval'),initialHistory.items[0]);
   const amendment=events.find(e=>e.kind==='amendment');
   assert.equal(amendment.previous_cents,initial);assert.equal(amendment.new_cents,winner.exposureLimitCents);
   assert.equal(amendment.profile_version,target.profileVersion+1);assert.equal(amendment.reason,winner.reason);
   const otherHistory=(await check('second','/api/v1/staff/deal-brokers/'+other.id+'/exposure-history',200)).json();
   assert.equal(otherHistory.items.length,1);assert.equal(otherHistory.items[0].id,other.event);
   assert.equal(otherHistory.items[0].exposure_source,'default');assert.equal(otherHistory.items[0].reason,null);
   assert.ok(!events.some(e=>e.id===other.event));
   // A role-version change invalidates earlier exposure confirmation as well.
   const status=await check('first',root+'/status',200,'PATCH',{profileVersion:target.profileVersion+1,roleVersion:target.roleVersion,status:'suspended',reason:'Synthetic no-commitment suspension'});
   assert.equal(status.json().roleVersion,target.roleVersion+1);
   await check('second',root+'/exposure',409,'PATCH',{...body,profileVersion:target.profileVersion+1},'stale_version');
   await assert.rejects(runtime.query('UPDATE public.manager_profiles SET exposure_limit=exposure_limit WHERE false'),e=>e.code==='42501');
   assert.deepEqual(await state(),before);
  }finally{
   if(app)await app.close();
   await runtime.end();
   await owner.end();
  }
});
