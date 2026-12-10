import assert from 'node:assert/strict';
import {writeFileSync} from 'node:fs';
import {token} from './identity.mjs';
const base='http://127.0.0.1:58080/api/v1';
async function call(subject,path,method='GET',body,expected=200){
 const r=await fetch(base+path,{method,headers:{Authorization:'Bearer '+token(subject),...(body?{'Content-Type':'application/json'}:{})},...(body?{body:JSON.stringify(body)}:{})});
 const result=await r.json();
 assert.equal(r.status,expected,method+' '+path+' '+JSON.stringify(result));return result;
}
const records={};
for(const subject of ['investor','broker','foreign-investor']){
 records[subject]=await call(subject,'/auth/register','POST',{firstName:'Synthetic',displayName:'ADM006 '+subject},201);
}
const legal=(await call('investor','/me/kyc/legal-documents')).items;
assert.ok(Array.isArray(legal)&&legal.length>=2,'Published legal documents required');
const countries=(await call('investor','/meta/countries')).items;
const country=countries.find(x=>x.iso2==='IN').id;
const docs=[];
for(const documentType of ['photo_id','proof_of_address']){
 const r=await call('investor','/me/documents','POST',{documentType,mimeType:'application/pdf',filename:'synthetic.pdf',base64:Buffer.from('%PDF-1.4\nSynthetic ADM006 evidence\n%%EOF\n').toString('base64')},201);docs.push(r.documentVersionId);
}
const draft=await call('investor','/me/applications','POST',{applicationType:'identity_kyc'},201);
const submitted=await call('investor','/me/applications/'+draft.id+'/submit','POST',{firstName:'Synthetic',lastName:'Investor',mobile:'+919999999999',address:{line1:'Synthetic address',city:'Test city'},legalDocumentIds:legal.map(x=>x.id),version:draft.version,dateOfBirth:'1990-01-01',nationalityId:country,residenceId:country,occupation:'Test',sourceOfFunds:'Test',idType:'passport',idNumber:'ADM006-SYNTHETIC',documentVersionIds:docs,acknowledged:true});
records.kyc={id:submitted.approvalRequestId,docs};
writeFileSync(new URL('./.state/records.json',import.meta.url),JSON.stringify(records),{mode:0o600,flag:'wx'});
