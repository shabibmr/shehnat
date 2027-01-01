import test from 'node:test';
import assert from 'node:assert/strict';
import Fastify from 'fastify';
import {buildApp} from '../dist/app.js';
import {adminListingResponses as schemas,adminReviewResponses} from '../dist/admin-read-contracts.js';
const config={databaseUrl:'',issuer:'https://id.example.invalid/',audience:'test',jwksUrl:'https://id.example.invalid/jwks',port:8080,swagger:false};
const id='01900000-0000-7000-8000-000000000001',date='2026-01-01T00:00:00+00:00';
const flags={shareholderListing:false,managerShareholder:false,waiverRequested:false,financialExecutionEnabled:false};
const fixtures=[
 ['queue',{items:[{id,listing_number:'TEST',status:'in_review',version:1,name:'Synthetic',funding_target_cents:'9007199254740993',expected_sale_cents:'9007199254740999',cycle_days:10,shareholder:flags}]}],
 ['detail',{id,listingId:id,revision:1,version:2,assessments:[{id,market_price_cents:null,assessment:null,outcome:'review',assessed_by:id,created_at:date}],documents:[{id,mime_type:'application/pdf',size_bytes:'123',purpose:'listing_evidence'}]}],
 ['assessment',{id,version:2}],['termsOffer',{id,approval_request_id:id,listing_version_id:id,proposed_by:id,manager_capital_pct:20,investor_profit_pct:40,minimum_investment_cents:'9007199254740993',reason:'Synthetic',created_at:date,expires_at:date}],
 ['decision',{status:'approved',version:2,listingStatus:'live',listingVersion:3}],
];
test('listing response schemas preserve exact wire projections and raw evidence bytes',async()=>{
 const app=Fastify();fixtures.forEach(([key,value],i)=>app.get('/fixture/'+i,{schema:{response:schemas[key]}},async()=>value));
 const mime=['application/pdf','image/jpeg','image/png'];const bytes=Buffer.from([0,1,128,255,13,10]);
 mime.forEach((m,i)=>app.get('/bytes/'+i,{schema:{response:schemas.binary}},async(req,reply)=>reply.type(m).send(bytes)));
 const kyc={applicationId:id,applicationType:'identity_kyc',previousExpiryDate:null,revision:1,version:2,displayName:null,submission:{},documents:[],checks:[{id,notes:'Scoped note',created_at:date,check_type:'identity',result:'pass',status:'completed',reviewed_by:id,reviewed_at:date,expires_at:null}]};
 app.get('/kyc',{schema:{response:adminReviewResponses.kycDetail}},async()=>kyc);
 try{for(const [i,[key,value]] of fixtures.entries()){const r=await app.inject('/fixture/'+i);assert.equal(r.statusCode,200,key+' '+r.body);assert.deepEqual(r.json(),value,key)}
 for(const [i,m] of mime.entries()){const r=await app.inject('/bytes/'+i);assert.equal(r.statusCode,200);assert.equal(r.headers['content-type'],m);assert.deepEqual(r.rawPayload,bytes)}
 assert.deepEqual((await app.inject('/kyc')).json(),kyc);
 }finally{await app.close()}
});
test('registered listing and evidence operations expose correct media types and errors',async()=>{
 const app=await buildApp(config,{},async()=>{throw Error('unexpected auth')});
 try{await app.ready();const spec=app.swagger();for(const [method,path,key] of [["get","/api/v1/staff/listings","queue"],["get","/api/v1/staff/listing-reviews/{id}","detail"],["post","/api/v1/staff/listing-reviews/{id}/assessment","assessment"],["post","/api/v1/staff/listing-reviews/{id}/terms-offer","termsOffer"],["post","/api/v1/staff/listing-reviews/{id}/decision","decision"],["get","/api/v1/staff/listing-reviews/{id}/documents/{documentId}","binary"],["get","/api/v1/staff/kyc/{id}/documents/{documentId}","binary"],["get","/api/v1/staff/manager-applications/{id}/documents/{documentId}","binary"]]){
 const responses=spec.paths[path][method].responses;
 if(key==='binary'){for(const m of ['application/pdf','image/jpeg','image/png'])assert.equal(responses['200'].content[m].schema.format,'binary',path+' '+m)}
 else assert.ok(responses['200'].content['application/json'].schema.required.length,method+' '+path);
 for(const status of ['400','401','403','404','409','422','429','500','503'])assert.deepEqual(responses[status].content['application/json'].schema.required.slice().sort(),['code','requestId']);
 }}finally{await app.close()}
});
