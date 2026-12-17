import test from 'node:test';
import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import Fastify from 'fastify';
import {registerSales} from '../dist/sales.js';
import {ApiError} from '../dist/auth.js';

const actorId='10000000-0000-4000-8000-000000000001';
const shipmentId='10000000-0000-4000-8000-000000000002';
const data=Buffer.from('%PDF-1.4 synthetic');
const sha256=createHash('sha256').update(data).digest('hex');
async function scenario({denied=false,badDigest=false,uncertain=false,filename='invoice.pdf'}={}){
 const calls=[],removed=[];
 const query=async(sql,args)=>{
  if(sql.includes('FROM users u'))return {rowCount:1,rows:[{id:actorId,account_type:'customer',party_id:actorId,permissions:[]}]};
  calls.push({sql,args});
  if(sql.includes('sale_read')&&denied)throw Object.assign(Error('denied'),{code:'42501'});
  if(sql==='COMMIT'&&uncertain&&calls.some(x=>x.sql.includes('sale_evidence_upload')))throw Error('connection lost');
  return {rows:[{result:{documentVersionId:shipmentId,scanStatus:'clean'}}]};
 };
 const pool={query,connect:async()=>({query,release(){}})};
 let saves=0;
 const store={save:async()=>{saves++;return {storageKey:'synthetic',keyId:'test',sha256:badDigest?'0'.repeat(64):sha256}},remove:async key=>{removed.push(key)}};
 const app=Fastify();
 app.setErrorHandler((e,req,reply)=>reply.code(e instanceof ApiError?e.statusCode:500).send({code:e instanceof ApiError?e.code:'internal_error',requestId:req.id}));
 registerSales(app,pool,async()=>({issuer:'test',subject:'broker',emailVerified:true}),store);
 try{
  const response=await app.inject({method:'POST',url:'/api/v1/shipments/'+shipmentId+'/sale-evidence',headers:{authorization:'Bearer synthetic'},payload:{documentType:'sale_invoice',filename,mimeType:'application/pdf',base64:data.toString('base64')}});
  return {response,calls,removed,saves};
 }finally{await app.close()}
}
test('sale evidence rejects storage digest mismatch before metadata write',async()=>{
 const x=await scenario({badDigest:true});
 assert.equal(x.response.statusCode,503);assert.equal(x.response.json().code,'evidence_corrupt');
 assert.deepEqual(x.removed,['synthetic']);assert.equal(x.calls.some(c=>c.sql.includes('sale_evidence_upload')),false);
});
test('sale evidence denies foreign shipment before saving',async()=>{
 const x=await scenario({denied:true});assert.equal(x.response.statusCode,403);assert.equal(x.saves,0);
});
test('sale evidence binds verified digest and authenticated actor to metadata',async()=>{
 const x=await scenario();assert.equal(x.response.statusCode,201,x.response.body);
 assert.equal(x.response.headers['cache-control'],'no-store');
 const call=x.calls.find(c=>c.sql.includes('sale_evidence_upload'));
 assert.equal(call.args[0],actorId);assert.equal(call.args[1],shipmentId);assert.equal(call.args[6],sha256);assert.deepEqual(x.removed,[]);
});
test('sale evidence retains storage on uncertain metadata commit',async()=>{
 const x=await scenario({uncertain:true});assert.equal(x.response.statusCode,500);assert.equal(x.response.json().code,'internal_error');assert.ok(x.calls.some(c=>c.sql.includes('sale_evidence_upload')));assert.ok(x.calls.some(c=>c.sql==='ROLLBACK'));assert.deepEqual(x.removed,[]);
});
test('sale evidence rejects whitespace-only filename before saving',async()=>{
 const x=await scenario({filename:'   '});assert.equal(x.response.statusCode,400);assert.equal(x.saves,0);
});
