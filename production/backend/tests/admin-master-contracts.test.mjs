import test from 'node:test';
import assert from 'node:assert/strict';
import Fastify from 'fastify';
import {buildApp} from '../dist/app.js';
import {adminMasterResponses as schemas} from '../dist/admin-read-contracts.js';
const config={databaseUrl:'',issuer:'https://id.example.invalid/',audience:'test',jwksUrl:'https://id.example.invalid/jwks',port:8080,swagger:false};
const id='01900000-0000-7000-8000-000000000001',date='2026-01-01T00:00:00+00:00';
const cat={id,code:'test',name:'Synthetic',description:null,parent_id:null,sort_order:0,is_active:true,version:1};
const goods={id,name:'Synthetic',reason:'Test',is_active:false,version:2,created_at:date,updated_at:date};
const restriction={id,country_id:id,restriction_type:'all',reason:'Test',effective_from:date,effective_to:null,created_by:id,revoked_at:null,revoked_by:null,created_at:date,version:1};
const product={id,code:'rice',name:'Synthetic',category_id:id,unit:'bag',description:null,hs_code:'100630',grade:null,packaging:null,net_weight_kg:'25.500',origin_country_id:null,shelf_life_days:null,storage_conditions:null,certificates:['Origin'],is_active:true,version:1,created_at:date,updated_at:date};
const unit={id,code:'bag',name:'Synthetic',is_active:true,version:1,created_at:date,updated_at:date};
const country={id,iso2:'AE',iso3:'ARE',name:'Synthetic',phone_code:null,is_active:true,version:1,updated_at:date};
const currency={id,code:'USD',name:'Synthetic',symbol:'$',minor_units:2,is_active:true,version:1,created_at:date,updated_at:date};
const port={id,code:'INMUN',name:'Synthetic',country_id:id,is_active:true,version:1,created_at:date,updated_at:date};
const fixtures=[
 ['countryList',{items:[{...country,restrictions:['all']}]}],['countrySave',country],['currencyList',{items:[currency]}],['currencySave',currency],
 ['portList',{items:[port]}],['portSave',port],
 ['unitList',{items:[unit]}],['unitSave',unit],
 ['productList',{items:[product],hasMore:false}],['productSave',product],
 ['masterList',{items:[cat],hasMore:false}],['masterList',{items:[goods],hasMore:true}],
 ['masterList',{items:[restriction],hasMore:false}],['masterList',{items:[],hasMore:false}],
 ['categorySave',cat],['countryBlock',restriction],['goodsSave',goods],
 ['shareholders',{items:[{party_id:id,display_name:null,status:'active',version:1,approved_at:null,reason:null}],hasMore:false}],
 ['shareholderSave',{partyId:id,status:'active',version:2}],
 ['waiverAssessment',{listingId:id,listingVersionId:id,listingStatus:'draft',buyerPartyId:id,eligibleShareholderBuyer:true,draftEligible:true,managerDepositPct:'20.00',executionEnabled:false,approvalRequired:true,financialRulesAndShariaReviewRequired:true}],
];
test('master serializers preserve polymorphic rows, nulls and exact decimal strings',async()=>{
 const app=Fastify();fixtures.forEach(([key,value],i)=>app.get('/fixture/'+i,{schema:{response:schemas[key]}},async()=>value));
 try{for(const [i,[key,value]] of fixtures.entries()){const r=await app.inject('/fixture/'+i);assert.equal(r.statusCode,200,key+' '+r.body);assert.deepEqual(r.json(),value,key)}}finally{await app.close()}
});
test('all ten master and shareholder operations publish concrete success and error schemas',async()=>{
 const app=await buildApp(config,{},async()=>{throw Error('unexpected auth')});
 try{await app.ready();const spec=app.swagger();
 for(const [method,path] of [["get","/api/v1/staff/master-data/{kind}"],["post","/api/v1/staff/master-data/{kind}/categories"],["post","/api/v1/staff/master-data/country-restrictions"],["post","/api/v1/staff/master-data/country-restrictions/{id}/revoke"],["post","/api/v1/staff/master-data/prohibited-goods"],["get","/api/v1/staff/master-data/countries"],["post","/api/v1/staff/master-data/countries"],["get","/api/v1/staff/master-data/currencies"],["post","/api/v1/staff/master-data/currencies"],["get","/api/v1/staff/master-data/products"],["post","/api/v1/staff/master-data/products"],["get","/api/v1/staff/master-data/units"],["post","/api/v1/staff/master-data/units"],["get","/api/v1/staff/master-data/ports"],["post","/api/v1/staff/master-data/ports"],["get","/api/v1/staff/shareholders"],["post","/api/v1/staff/shareholders/{id}"],["get","/api/v1/staff/listings/{id}/waiver-assessment"]]){
 const responses=spec.paths[path][method].responses;
 assert.ok(responses['200'].content['application/json'].schema.required.length,method+' '+path);
 for(const status of ['400','401','403','404','409','422','429','500','503'])assert.deepEqual(responses[status].content['application/json'].schema.required.slice().sort(),['code','requestId']);
 }}finally{await app.close()}
});
