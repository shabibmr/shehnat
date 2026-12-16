import test from 'node:test';
import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import Fastify from 'fastify';
import {registerStepOperations} from '../dist/step-operations.js';
import {ApiError} from '../dist/auth.js';
const actorId='01900000-0000-7000-8000-000000000001',shipmentId='01900000-0000-7000-8000-000000000002',stepId='01900000-0000-7000-8000-000000000003',doc='01900000-0000-7000-8000-000000000004',key='01900000-0000-7000-8000-000000000005';
const scope={shipmentId,stepId,planRevision:2,executionVersion:3},url='/api/v1/shipments/'+shipmentId+'/steps/'+stepId,params='?planRevision=2&executionVersion=3';
const bytes=Buffer.from('%PDF-synthetic'),payload={planRevision:2,executionVersion:3,documentType:'inspection',requestKey:key,filename:'test.pdf',mimeType:'application/pdf',base64:bytes.toString('base64')};
function fixture({deny=false,replay=false,uncertain=false,foreign=false,unsafe=false,rejected=false,customer=false}={}){
 let saved=0,removed=0,writes=0,reads=0;
 const pool={async query(sql,args){if(sql.includes('oidc_issuer'))return {rowCount:1,rows:[{id:actorId,account_type:customer?'customer':'staff',permissions:[]}]};reads++;if(deny)throw Object.assign(Error('denied'),{code:'42501'});assert.deepEqual(args.slice(0,5),[actorId,shipmentId,stepId,2,3]);return {rows:[{result:sql.includes('assignees')?{...scope,ownerKind:'operations',currentAssignee:null,canClear:false,items:[{id:actorId,displayName:null}],hasMore:false}:{...scope,requirements:[{documentType:'inspection',required:true}],items:[],hasMore:false}}]}},async connect(){return {async query(sql,args){if(sql.includes('ops_step_evidence_upload')){writes++;assert.deepEqual(args.slice(0,7),[actorId,shipmentId,stepId,2,3,'inspection',key]);if(rejected)throw Object.assign(Error('conflict'),{code:'40001'});return {rows:[{result:{shipmentId:foreign?doc:shipmentId,stepId,documentType:'inspection',documentVersionId:doc,scanStatus:'clean',replayed:replay}}]}}if(sql==='COMMIT'&&uncertain)throw Error('lost connection');return {rows:[]}},release(){}}}};
 const store={async save(data){saved++;if(unsafe)throw new ApiError(422,'unsafe_document');return {storageKey:'a'.repeat(64),keyId:'test',sha256:createHash('sha256').update(data).digest('hex')}},async remove(){removed++}};
 const app=Fastify({ajv:{customOptions:{coerceTypes:false,removeAdditional:false}}});
 app.setErrorHandler((e,req,reply)=>reply.code(e instanceof ApiError?e.statusCode:e.statusCode??500).send({code:e instanceof ApiError?e.code:'internal_error',requestId:req.id}));
 registerStepOperations(app,pool,async()=>({issuer:'test',subject:'actor',emailVerified:true}),store);
 const call=(method,path,body)=>app.inject({method,url:path,headers:{authorization:'Bearer test'},...(body?{payload:body}:{})});
 return {app,call,counts:()=>({saved,removed,writes,reads})};
}
test('Step endpoints authorize and bind read scope, no-store, bounded query and no unrestricted fields',async()=>{const f=fixture();try{
 const res=await f.call('GET',url+'/eligible-assignees'+params);assert.equal(res.statusCode,200,res.body);assert.equal(res.headers['cache-control'],'no-store');assert.deepEqual(res.json().items,[{id:actorId,displayName:null}]);
 assert.equal((await f.call('GET',url+'/evidence'+params+'&limit=101')).statusCode,400);
 assert.equal((await f.call('GET',url+'/evidence?planRevision=2147483648&executionVersion=3')).statusCode,400);
 }finally{await f.app.close()}});
test('denial, wrong requirement or scanner rejection does not register document metadata',async()=>{for(const [options,body,status,saved] of [[{deny:true},payload,403,0],[{customer:true},payload,403,0],[{}, {...payload,documentType:'other'},422,0],[{unsafe:true},payload,422,1]]){const f=fixture(options);try{assert.equal((await f.call('POST',url+'/evidence',body)).statusCode,status);assert.equal(f.counts().saved,saved);assert.equal(f.counts().writes,0)}finally{await f.app.close()}}});
test('new upload and replay have exact receipts; only replay and definite SQL rejection remove new storage',async()=>{for(const [options,status,removed] of [[{},201,0],[{replay:true},200,1],[{rejected:true},409,1],[{uncertain:true},500,0],[{foreign:true},503,0]]){const f=fixture(options);try{const res=await f.call('POST',url+'/evidence',payload);assert.equal(res.statusCode,status,res.body);assert.equal(f.counts().removed,removed);assert.equal(f.counts().writes,1);if(status===200||status===201)assert.equal(res.json().documentVersionId,doc)}finally{await f.app.close()}}});
