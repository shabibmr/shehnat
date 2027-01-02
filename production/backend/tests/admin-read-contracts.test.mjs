import test from 'node:test';
import assert from 'node:assert/strict';
import {buildApp} from '../dist/app.js';

const config={databaseUrl:'',issuer:'https://id.example.invalid/',audience:'test',
  jwksUrl:'https://id.example.invalid/jwks',port:8080,swagger:false};
const id='01900000-0000-7000-8000-000000000001';
const queue={id,subject_type:'identity_kyc',status:'pending',current_step_id:id,
  assigned_to:null,version:2};
const rejected={id,application_type:'identity_kyc',status:'rejected',version:3,
  current_revision:2,display_name:null,decision_reason:'Correction required'};
const country={id,iso2:'IN',iso3:'IND',name:'India',phone_code:null};
const category={id,code:'test',name:'Test',parent_id:null};
const headers={authorization:'Bearer test'};
const pool={query:async(sql)=>{
  if(sql.includes('FROM users u'))return {rowCount:1,rows:[{id,account_type:'staff',
    party_id:null,permissions:['application.review','application.approve']}]};
  if(sql.includes('staff_is_registration_owner'))return {rows:[{result:true}]};
  if(sql.includes('staff_approval_queue'))return {rows:[{result:[{...queue,requested_at:'ignored'}]}]};
  if(sql.includes('staff_rejected_registrations'))return {rows:[{result:[rejected]}]};
  if(sql.includes('staff_eligible_reviewers'))return {rows:[{result:{items:[{id,email:'reviewer@example.invalid',username:null}],hasMore:false}}]};
  if(sql.includes('FROM countries'))return {rows:[country]};
  if(sql.includes('FROM product_categories'))return {rows:[category]};
  throw Error('Unexpected SQL');
}};
const verify=async()=>({issuer:config.issuer,subject:'staff',emailVerified:true});
const cases=[
  ['/api/v1/me',{id,accountType:'staff',partyId:null,permissions:['application.review','application.approve'],canReopenRegistrations:true}],
  ['/api/v1/meta/countries',{items:[country]}],
  ['/api/v1/meta/categories',{items:[category]}],
  ['/api/v1/staff/approvals',{items:[queue]}],
  ['/api/v1/staff/registrations/rejected',{items:[rejected]}],
  ['/api/v1/staff/approvals/'+id+'/reviewers',{items:[{id,email:'reviewer@example.invalid',username:null}],hasMore:false}],
];

test('Admin read contracts preserve existing HTTP payloads and nullable fields',async()=>{
  const app=await buildApp(config,pool,verify);
  try{
    for(const [url,expected] of cases){
      const res=await app.inject({url,headers});
      assert.equal(res.statusCode,200,url);
      assert.deepEqual(res.json(),expected,url);
    }
    for(const [url] of cases.filter(([url])=>!url.includes('/meta/'))){
      const res=await app.inject(url);
      assert.equal(res.statusCode,401,url);
      assert.deepEqual(Object.keys(res.json()).sort(),['code','requestId']);
      assert.equal(res.json().code,'authentication_required');
      assert.equal(typeof res.json().requestId,'string');
      assert.ok(res.json().requestId.length>0);
    }
  }finally{await app.close()}
});

test('OpenAPI publishes concrete success and error schemas without enabling Swagger UI',async()=>{
  const app=await buildApp(config,pool,verify);
  try{
    await app.ready();
    const spec=app.swagger();
    for(const [url] of cases){
      const path=url.replace(id,'{id}');
      const operation=spec.paths[path].get;
      for(const status of ['200','401','403','409','429','500','503']){
        const schema=operation.responses[status]?.content?.['application/json']?.schema;
        assert.ok(schema,path+' '+status);
        assert.ok(schema.required?.length,path+' '+status+' required fields');
        if(status!=='200')assert.deepEqual(schema.required.slice().sort(),['code','requestId']);
      }
    }
    assert.equal((await app.inject('/documentation/json')).statusCode,404);
  }finally{await app.close()}
});
