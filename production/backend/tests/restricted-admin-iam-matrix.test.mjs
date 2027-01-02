import test from 'node:test';
import assert from 'node:assert/strict';
import {randomUUID} from 'node:crypto';
import {Pool} from 'pg';
import {buildApp} from '../dist/app.js';
import {assertRestrictedRuntime} from '../dist/db.js';

const runtimeUrl=process.env.RESTRICTED_ONBOARDING_DATABASE_URL;
const ownerUrl=process.env.DATABASE_URL;
function disposable(url){
  const u=new URL(url);
  assert.ok(['127.0.0.1','localhost','[::1]'].includes(u.hostname),'IAM fixtures require local disposable database');
  assert.ok(['/shehnat_ci','/adm006_validation'].includes(u.pathname),'IAM fixtures require a named disposable CI database');
  return u;
}

test('actual restricted runtime enforces single-role Admin IAM boundaries and current role revocation',
  {skip:!runtimeUrl||!ownerUrl},async()=>{
  const runtimeAddress=disposable(runtimeUrl),ownerAddress=disposable(ownerUrl);
  assert.equal(runtimeAddress.host,ownerAddress.host);
  assert.equal(runtimeAddress.pathname,ownerAddress.pathname);
  assert.equal(runtimeAddress.username,'shehnat_ci_onboarding');
  const owner=new Pool({connectionString:ownerUrl}),runtime=new Pool({connectionString:runtimeUrl});
  const config={databaseUrl:runtimeUrl,issuer:'https://admin-iam-matrix-ci.invalid/',audience:'ci',
    jwksUrl:'https://admin-iam-matrix-ci.invalid/jwks',port:8080,swagger:false};
  const actors={};
  let app;
  try{
    await assertRestrictedRuntime(runtime);
    for(const role of ['owner','reviewer','operations','finance','customer']){
      const token=randomUUID();
      const type=role==='customer'?'customer':'staff';
      const {rows:[user]}=await owner.query(
        "INSERT INTO users(email,password_hash,account_type,status,oidc_issuer,oidc_subject) VALUES($1,'!ci',$2,'active',$3,$4) RETURNING id,version",
        [token+'@example.invalid',type,config.issuer,token]);
      const grant=await owner.query('INSERT INTO user_roles(user_id,role_id) SELECT $1,id FROM roles WHERE code=$2',[user.id,role]);
      assert.equal(grant.rowCount,1,'seed role '+role);
      actors[role]={...user,token};
    }
    app=await buildApp(config,runtime,async token=>({
      issuer:config.issuer,subject:token,email:token+'@example.invalid',emailVerified:true,
      requireStaffMfa:true,secondFactor:'totp'
    }));
    const call=(role,url,method='GET',payload)=>app.inject({
      method,url,remoteAddress:'127.0.0.'+(10+Object.keys(actors).indexOf(role)),headers:{authorization:'Bearer '+actors[role].token},...(payload?{payload}:{})
    });
    const check=async(role,url,status,code,method='GET',payload)=>{
      const res=await call(role,url,method,payload);
      assert.equal(res.statusCode,status,role+' '+method+' '+url+' '+res.body);
      if(code)assert.equal(res.json().code,code);
      return res;
    };
    const staff='/api/v1/staff';
    for(const role of ['owner','reviewer','operations','finance']){
      const me=(await check(role,'/api/v1/me',200)).json();
      assert.equal(me.id,actors[role].id);
      assert.equal(me.accountType,'staff');
      const identity=(await check(role,staff+'/identity',200)).json();
      assert.equal(identity.id,actors[role].id);
      assert.deepEqual(identity.roles,[role]);
      for(const perm of ['application.review','application.approve','listing.review','listing.approve']){
        assert.equal(me.permissions.includes(perm),['owner','reviewer'].includes(role),role+' '+perm);
      }
      assert.equal(me.permissions.includes('settings.manage'),role==='owner');
      assert.equal(me.permissions.includes('treasury.manage'),['owner','finance'].includes(role));
      assert.equal(me.canReopenRegistrations,role==='owner');
    }
    for(const role of ['owner','reviewer']){
      await check(role,staff+'/approvals',200);
      await check(role,staff+'/approval-queue',200);
    }
    await check('owner',staff+'/directory?limit=1',200);
    await check('owner',staff+'/settings',200);
    await check('owner',staff+'/registrations/rejected',200);
    const target=actors.operations;
    const mutation={version:target.version,action:'display_name',value:'Forbidden mutation',reason:'Synthetic negative fixture'};
    for(const role of ['reviewer','operations','finance']){
      await check(role,staff+'/directory',403,'forbidden');
      await check(role,staff+'/directory/'+target.id,403,'forbidden','PATCH',mutation);
      await check(role,staff+'/settings',403,'forbidden');
    }
    await check('reviewer',staff+'/registrations/rejected',403,'owner_required');
    await check('reviewer',staff+'/registrations/'+randomUUID()+'/reopen',403,'owner_required','POST',
      {version:1,reason:'Synthetic negative fixture'});
    for(const role of ['operations','finance']){
      await check(role,staff+'/approvals',403,'forbidden');
      await check(role,staff+'/kyc/'+randomUUID(),403,'forbidden');
    }
    for(const role of ['reviewer','operations']){
      await check(role,staff+'/treasury/requests',403,'forbidden');
    }
    for(const url of [staff+'/identity',staff+'/directory',staff+'/approvals',staff+'/settings',staff+'/treasury/requests']){
      await check('customer',url,403,'staff_required');
    }
    // These read-only operations delegate role authority to SQL, not just the HTTP staff guard.
    const period='?from=2026-01-01&until=2026-01-02';
    const reportMatrix=[
      ['/reports/financial-activity'+period,['owner','finance']],
      ['/reports/treasury-activity'+period,['owner','finance']],
      ['/reports/operations-activity'+period,['owner','operations']],
      ['/reports/compliance-activity'+period,['owner']],
      ['/reports/listing-activity'+period,['owner']],
      ['/reports/listing-activity.csv'+period,['owner']],
      ['/reports/treasury-activity-full.csv'+period,['owner','finance']],
      ['/reports/treasury-export-jobs',['owner','finance']],
      ['/reports/management-overview',['owner']],
      ['/reports/compliance-overview',['owner']],
      ['/reports/operations-overview',['owner','operations']],
      ['/reports/operations-overdue',['owner','operations']],
      ['/reports/treasury-overview',['owner','finance']],
      ['/reports/financial-overview',['owner','finance']],
      ['/overrun/discovery',['owner','operations','finance']],
      ['/opportunities',['owner','operations','finance']],
      ['/active-deals',['owner','operations','finance']],
      ['/shipments',['owner','operations','finance']],
      ['/deal-brokers?limit=1',['owner']],
      ['/investors?limit=1',['owner','reviewer','finance']],
      ['/investors/hub',['owner','reviewer','finance']],
      ['/investments',['owner','finance']],
      ['/investments/options',['owner','finance']],
      ...['financial-rules','approval-workflows','step-templates'].map(kind=>['/configuration/'+kind,['owner']]),
      ['/configuration/proposals/baseline',['owner']],
      ['/configuration/proposals?limit=1',['owner']],
      ['/audit-log?limit=1',['owner']],
    ];
    for(const [suffix,allowed] of reportMatrix){
      for(const role of ['owner','reviewer','operations','finance']){
        await check(role,staff+suffix,allowed.includes(role)?200:403,allowed.includes(role)?undefined:'forbidden');
      }
    }
    for(const kind of ['financial-rules','approval-workflows','step-templates']){
      const url=staff+'/configuration/'+kind;
      const res=await check('owner',url,200);
      assert.equal(res.headers['cache-control'],'no-store');
      assert.ok(res.json().items.length<=100);
      for(const row of res.json().items)assert.deepEqual(Object.keys(row).sort(),['code','context','effective_from','effective_to','id','name','revision','status'].sort());
      await check('customer',url,403);
      await check('owner',url+'?offset=100001',400);
    }
    const templateRoot=staff+'/configuration/templates';
    const editorOptions=await check('owner',templateRoot+'/options',200);
    assert.equal(editorOptions.headers['cache-control'],'no-store');
    assert.equal(editorOptions.json().publicationAuthority,false);
    assert.ok(editorOptions.json().stages.every(s=>s.number>=1&&s.number<=5));
    for(const role of ['reviewer','operations','finance','customer'])await check(role,templateRoot+'/options',403);
    const templateId=(await owner.query("SELECT id FROM public.step_templates WHERE code='standard_export' ORDER BY revision DESC LIMIT 1")).rows[0].id;
    const templateUrl=templateRoot+'/step/'+templateId;
    const snapshot=(await check('owner',templateUrl,200)).json();
    assert.equal(snapshot.id,templateId);assert.equal(snapshot.publicationAuthority,false);
    for(const role of ['reviewer','operations','finance','customer'])await check(role,templateUrl,403);
    await check('owner',templateRoot+'/step/'+randomUUID(),404,'not_found');
    const draft={requestId:randomUUID(),kind:'step',code:'cfg_ci_'+randomUUID().replaceAll('-',''),name:'Synthetic restricted draft',subjectType:null,expected:null,items:snapshot.items,reason:'Synthetic restricted draft fixture'};
    for(const role of ['reviewer','operations','finance','customer'])await check(role,templateRoot+'/drafts',403,undefined,'POST',draft);
    assert.deepEqual((await check('owner',templateRoot+'/reconcile',200,undefined,'POST',draft)).json(),{state:'not_observed',receipt:null,publicationAuthority:false});
    for(const role of ['reviewer','operations','finance','customer'])await check(role,templateRoot+'/reconcile',403,undefined,'POST',draft);
    const saved=await check('owner',templateRoot+'/drafts',200,undefined,'POST',draft);
    const first=saved.json();
    assert.deepEqual((await check('owner',templateRoot+'/reconcile',200,undefined,'POST',draft)).json(),{state:'recorded',receipt:first,publicationAuthority:false});
    await check('owner',templateRoot+'/reconcile',409,'configuration_request_conflict','POST',{...draft,reason:'Conflicting request'});
    assert.equal(first.status,'draft');assert.equal(first.revision,1);assert.equal(first.publicationAuthority,false);
    assert.deepEqual((await check('owner',templateRoot+'/drafts',200,undefined,'POST',draft)).json(),first);
    await check('owner',templateRoot+'/drafts',409,'stale_version','POST',{...draft,requestId:randomUUID()});
    const next={...draft,requestId:randomUUID(),name:'Synthetic revised draft',expected:first};
    const revised=await check('owner',templateRoot+'/drafts',200,undefined,'POST',next);
    assert.equal(revised.json().revision,2);assert.equal(revised.json().status,'draft');
    assert.deepEqual((await check('owner',templateRoot+'/step/'+first.id,200)).json(),first);
    assert.deepEqual((await check('owner',templateUrl,200)).json(),snapshot);
    await check('owner',templateRoot+'/publish',404,undefined,'POST',draft);
    const proposalRoot=staff+'/configuration/proposals';
    const current=await check('owner',proposalRoot+'/baseline',200);
    assert.equal(current.headers['cache-control'],'no-store');
    assert.equal(current.json().publicationAuthority,false);
    const proposalPage=await check('owner',proposalRoot+'?limit=1',200);
    assert.equal(proposalPage.headers['cache-control'],'no-store');
    assert.ok(proposalPage.json().items.length<=1);
    await check('owner',proposalRoot+'?limit=101',400);
    const invalidBase={requestId:randomUUID(),baseId:randomUUID(),baseRevision:1,changes:{shareholderShareBps:7501},reason:'Synthetic stale baseline',supersedesId:null};
    assert.deepEqual((await check('owner',proposalRoot+'/reconcile',200,undefined,'POST',invalidBase)).json(),{state:'not_observed',receipt:null,publicationAuthority:false});
    for(const role of ['reviewer','finance','operations','customer'])await check(role,proposalRoot+'/reconcile',403,undefined,'POST',invalidBase);
    await check('owner',proposalRoot,409,'stale_version','POST',invalidBase);
    assert.deepEqual((await check('owner',proposalRoot+'/reconcile',200,undefined,'POST',invalidBase)).json(),{state:'not_observed',receipt:null,publicationAuthority:false});
    for(const role of ['reviewer','finance','operations','customer'])await check(role,proposalRoot,403,undefined,'POST',invalidBase);
    await check('owner',proposalRoot+'/review',404,undefined,'POST',invalidBase);
    for(const role of ['owner','reviewer','operations','finance']){
      const caps=(await check(role,staff+'/overrun/capabilities',200)).json();
      assert.equal(caps.operations,['owner','operations'].includes(role));
      assert.equal(caps.finance,['owner','finance'].includes(role));
    }
    for(const role of ['owner','reviewer','operations','finance']){
      const canReview=['owner','reviewer'].includes(role);
      await check(role,staff+'/listings',canReview?200:403,canReview?undefined:'forbidden');
    }
    for(const role of ['reviewer','operations','finance']){
      await check(role,staff+'/directory',403,'forbidden','POST',{username:'synthetic.denied',password:'synthetic-password',name:'Synthetic',role:'reviewer',reason:'Synthetic denial'});
    }
    assert.equal((await owner.query("SELECT count(*)::int n FROM users WHERE staff_username='synthetic.denied'")).rows[0].n,0);
    const unchanged=(await owner.query('SELECT version,staff_display_name FROM users WHERE id=$1',[target.id])).rows[0];
    assert.equal(unchanged.version,target.version);
    assert.equal(unchanged.staff_display_name,null);
    // Two concurrent owner commands share the same target version. Exactly one
    // role grant may commit; the stale command must leave no role or audit row.
    const targetUrl=staff+'/directory/'+target.id;
    const grantRoles=['finance','reviewer'];
    const grants=await Promise.all(grantRoles.map(value=>call('owner',targetUrl,'PATCH',
      {version:target.version,action:'grant_role',value,reason:'Synthetic concurrent grant'})));
    assert.deepEqual(grants.map(r=>r.statusCode).sort(),[200,409],grants.map(r=>r.body).join('\n'));
    const won=grants.findIndex(r=>r.statusCode===200);
    const granted=grantRoles[won];
    assert.equal(grants[1-won].json().code,'stale_version');
    assert.deepEqual(grants[won].json(),{id:target.id,version:target.version+1});
    assert.equal(grants[won].headers['cache-control'],'no-store');
    assert.deepEqual((await check('operations',staff+'/identity',200)).json().roles.sort(),['operations',granted].sort());
    const meGranted=(await check('operations','/api/v1/me',200)).json();
    const addedPermission=granted==='finance'?'treasury.manage':'application.review';
    assert.ok(meGranted.permissions.includes(addedPermission));
    const revoked=await check('owner',targetUrl,200,undefined,'PATCH',
      {version:target.version+1,action:'revoke_role',value:granted,reason:'Synthetic revoke'});
    assert.deepEqual(revoked.json(),{id:target.id,version:target.version+2});
    assert.deepEqual((await check('operations',staff+'/identity',200)).json().roles,['operations']);
    assert.equal((await check('operations','/api/v1/me',200)).json().permissions.includes(addedPermission),false);
    await check('owner',targetUrl,403,'forbidden','PATCH',
      {version:target.version+2,action:'revoke_role',value:'operations',reason:'Synthetic final-role denial'});
    await check('owner',targetUrl,400,'invalid_request','PATCH',
      {version:target.version+2,action:'grant_role',value:'owner',reason:'Synthetic owner grant denial'});
    const roleAudit=(await owner.query("SELECT action,details->>'role' AS role FROM audit_logs WHERE actor_id=$1 AND entity_id=$2 AND action IN ('staff.role.grant','staff.role.revoke') ORDER BY action",[actors.owner.id,target.id])).rows;
    assert.deepEqual(roleAudit,[{action:'staff.role.grant',role:granted},{action:'staff.role.revoke',role:granted}]);
    assert.equal((await owner.query('SELECT version FROM users WHERE id=$1',[target.id])).rows[0].version,target.version+2);
    // Fixture-only revocation; the same synthetic bearer token must lose review permission.
    await owner.query("UPDATE user_roles SET revoked_at=now(),revoked_by=$2 WHERE user_id=$1 AND role_id=(SELECT id FROM roles WHERE code='reviewer')",[actors.reviewer.id,actors.owner.id]);
    await check('reviewer',staff+'/approvals',403,'forbidden');
    assert.equal((await check('reviewer','/api/v1/me',200)).json().permissions.includes('application.review'),false);
    // A custom role passes exactly the checks of the built-in role whose permissions it ticks.
    const token=randomUUID();
    const {rows:[custom]}=await owner.query(
      "INSERT INTO users(email,password_hash,account_type,status,oidc_issuer,oidc_subject) VALUES($1,'!ci','staff','active',$2,$3) RETURNING id,version",
      [token+'@example.invalid',config.issuer,token]);
    actors.custom={...custom,token};
    const roleName='Synthetic '+token.slice(0,8);
    const equivalents=[
      ['reviewer',['application.review','application.approve','listing.review','listing.approve']],
      ['finance',['treasury.manage','bank.verify']],
      ['operations',['shipment.operate']],
    ];
    const roleId=(await check('owner',staff+'/roles',201,undefined,'POST',{name:roleName,permissions:equivalents[0][1],reason:'Synthetic custom role'})).json().id;
    const code=(await check('owner',staff+'/roles',200)).json().items.find(r=>r.id===roleId).code;
    await check('owner',staff+'/directory/'+custom.id,200,undefined,'PATCH',{version:custom.version,action:'grant_role',value:code,reason:'Synthetic custom grant'});
    for(const [index,[builtIn,permissions]] of equivalents.entries()){
      if(index)await check('owner',staff+'/roles/'+roleId,200,undefined,'PATCH',
        {version:index,name:roleName,permissions,active:true,reason:'Synthetic custom change'});
      // A separate client address for each set stays under the API's per-minute limit.
      const as=url=>app.inject({url,remoteAddress:'127.0.1.'+index,headers:{authorization:'Bearer '+token}});
      const identity=(await as(staff+'/identity')).json();
      assert.deepEqual([identity.roles,identity.roleNames],[[code],[roleName]]);
      assert.deepEqual((await as('/api/v1/me')).json().permissions.toSorted(),permissions.toSorted());
      const expected=[
        ...reportMatrix.map(([suffix,allowed])=>[suffix,allowed.includes(builtIn)?200:403]),
        ['/approvals',builtIn==='reviewer'?200:403],
        ['/listings',builtIn==='reviewer'?200:403],
        ['/treasury/requests',builtIn==='finance'?200:403],
        ['/directory',403],['/roles',403],['/settings',403],
      ];
      const actual=[];
      for(const [suffix] of expected)actual.push([suffix,(await as(staff+suffix)).statusCode]);
      assert.deepEqual(actual,expected,'custom role equivalent to '+builtIn);
      const caps=(await as(staff+'/overrun/capabilities')).json();
      assert.deepEqual([caps.operations,caps.finance],[builtIn==='operations',builtIn==='finance']);
    }

    // The restricted login cannot bypass domain commands with raw writes.
    for(const sql of ['UPDATE public.users SET status=status WHERE false','UPDATE public.user_roles SET revoked_at=revoked_at WHERE false','UPDATE public.financial_rule_versions SET status=status WHERE false','UPDATE public.approval_workflows SET status=status WHERE false','UPDATE public.approval_workflow_steps SET name=name WHERE false','UPDATE public.step_templates SET status=status WHERE false','UPDATE public.step_template_items SET name=name WHERE false','UPDATE public.configuration_rule_proposals SET reason=reason WHERE false','DELETE FROM public.configuration_rule_reviews WHERE false']){
      await assert.rejects(runtime.query(sql),e=>e.code==='42501');
    }
  }finally{
    if(app)await app.close();
    await runtime.end();
    await owner.end();
  }
});
