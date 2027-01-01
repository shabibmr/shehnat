import test from 'node:test';
import assert from 'node:assert/strict';
import Fastify from 'fastify';
import {buildApp} from '../dist/app.js';
import {adminReviewResponses as schemas} from '../dist/admin-read-contracts.js';
const config={databaseUrl:'',issuer:'https://id.example.invalid/',audience:'test',jwksUrl:'https://id.example.invalid/jwks',port:8080,swagger:false};
const id='01900000-0000-7000-8000-000000000001';
const review={managerShareholder:true,shareholderListing:true,buyerPartyId:null,buyerName:null,buyerEligible:false,waiverRequested:false,version:1,canSelectBuyer:true,canAuthorizeWaiver:true,candidates:[],hasMore:false,financialExecutionEnabled:false,financialRulesReady:false,standInBps:null,standInCents:null,independentApprover:true};
const doc={id,document_type:'identity',mime_type:'application/pdf'};
const fixtures=[
 ['candidates',{items:[{id,display_name:null,shareholder_status:'not_designated',version:0,eligible:true}],hasMore:false}],
 ['shareholderSave',{partyId:id,status:'active',version:2}],
 ['review',review],['review',{...review,standInBps:2000,standInCents:'9007199254740993',candidates:[{id,display_name:null}]}],
 ['reviewSave',{buyerPartyId:null,waiverRequested:false,version:2,financialExecutionEnabled:false}],
 ['kycDetail',{applicationId:id,applicationType:'kyc_renewal',previousExpiryDate:'2026-01-01',revision:2,version:3,displayName:null,submission:{firstName:'Synthetic',address:{city:'Test'},legalDocumentIds:[id],acknowledged:true},documents:[{...doc,size_bytes:'12345'}],checks:[{check_type:'identity',result:null,status:'pending',reviewed_by:null,reviewed_at:null,expires_at:null}]}],
 ['managerDetail',{applicationId:id,version:1,profile:{tradingName:'Synthetic',yearsOfExperience:5,acknowledged:true},documents:[doc],defaultExposureLimitCents:'9007199254740993',exposureSettingVersion:1,canOverrideExposureLimit:false}],
];
test('review serializers preserve historical snapshots, nullable fields and exact cents',async()=>{
 const app=Fastify();fixtures.forEach(([key,value],i)=>app.get('/fixture/'+i,{schema:{response:schemas[key]}},async()=>value));
 try{for(const [i,[key,value]] of fixtures.entries()){const r=await app.inject('/fixture/'+i);assert.equal(r.statusCode,200,key+' '+r.body);assert.deepEqual(r.json(),value,key)}}finally{await app.close()}
});
test('all six review operations publish success and existing error contracts',async()=>{
 const app=await buildApp(config,{},async()=>{throw Error('unexpected auth')});
 try{await app.ready();const spec=app.swagger();
 for(const [method,path] of [["get","/api/v1/staff/shareholder-candidates"],["patch","/api/v1/staff/shareholders/{id}"],["get","/api/v1/staff/listing-reviews/{id}/shareholder"],["post","/api/v1/staff/listing-reviews/{id}/shareholder"],["get","/api/v1/staff/kyc/{id}"],["get","/api/v1/staff/manager-applications/{id}"]]){
 const responses=spec.paths[path][method].responses;
 assert.ok(responses['200'].content['application/json'].schema.required.length,method+' '+path);
 for(const status of ['400','401','403','404','409','422','429','500','503'])assert.deepEqual(responses[status].content['application/json'].schema.required.slice().sort(),['code','requestId']);
 }}finally{await app.close()}
});
