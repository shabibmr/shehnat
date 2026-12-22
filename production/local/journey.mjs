// Run after start.sh reports ready: prepares an investor who can fund a Wallet and invest.
import assert from 'node:assert/strict';
import {execFileSync} from 'node:child_process';
import {existsSync,readFileSync} from 'node:fs';
import {token} from './identity.mjs';
assert.ok(existsSync(new URL('./.state/ready',import.meta.url)),'Start the local stack first: bash production/local/start.sh');
const base='http://127.0.0.1:58080/api/v1',amountCents='2500000';
async function call(subject,path,method='GET',body,expected=200,headers={}){
 const r=await fetch(base+path,{method,headers:{Authorization:'Bearer '+token(subject),...(body?{'Content-Type':'application/json'}:{}),...headers},...(body?{body:JSON.stringify(body)}:{})});
 const result=await r.json();
 assert.equal(r.status,expected,method+' '+path+' '+JSON.stringify(result));return result;
}
const {partyId}=await call('funded-investor','/auth/register','POST',{firstName:'Synthetic',displayName:'Funded investor'},201);
execFileSync('psql',['postgresql://adm006_owner:adm006-disposable-owner@127.0.0.1:55418/adm006_browser','-X','-q','-v','ON_ERROR_STOP=1'],
 {input:readFileSync(new URL('./journey.sql',import.meta.url)),stdio:['pipe','ignore','inherit']});
// Real two-person manual Top-up: finance records, owner approves.
const proof=await call('finance-a','/staff/manual-topups/proof','POST',{partyId,filename:'advice.pdf',mimeType:'application/pdf',base64:Buffer.from('%PDF-1.4\nSynthetic transfer advice\n%%EOF\n').toString('base64')},201);
const {id}=await call('finance-a','/staff/manual-topups','POST',{partyId,amountCents,receivingAccountRef:'LOCAL-DEMO-USD',bankReference:'LOCAL-TRX-1',payerName:'Funded investor',receivedOn:new Date().toISOString().slice(0,10),proofDocumentVersionId:proof.documentVersionId},201,{'Idempotency-Key':'local-journey-topup'});
const detail=await call('owner','/staff/manual-topups/'+id);
await call('owner','/staff/manual-topups/'+id+'/decision','POST',{version:detail.version,action:'approve',payerNameConfirmed:true});
const wallet=await call('funded-investor','/me/wallet');
assert.equal(wallet.walletBalanceCents,amountCents);
console.log('Investor journey ready. Wallet: '+wallet.walletBalanceCents+' cents. Sign-in token: node production/local/identity.mjs token funded-investor');
