import assert from 'node:assert/strict';
import {writeFileSync} from 'node:fs';
import {execFileSync} from 'node:child_process';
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
const submitted=await call('investor','/me/applications/'+draft.id+'/submit','POST',{firstName:'Synthetic',lastName:'Investor',mobile:'+919999999999',address:{line1:'Synthetic address',city:'Test city'},legalDocumentIds:legal.map(x=>x.id),version:draft.version,dateOfBirth:'1990-01-01',nationalityId:country,residenceId:country,occupation:'Test',sourceOfFunds:'Test',idType:'passport',idNumber:'ADM006-SYNTHETIC',idExpiryDate:'2099-12-31',documentVersionIds:docs,acknowledged:true});
records.kyc={id:submitted.approvalRequestId,docs,applicationId:draft.id};
// Explicitly seeded, pre-approved synthetic KYC prerequisite for separate Broker fixture.
// No API privilege changes: this is the disposable migration-owner fixture boundary.
execFileSync('psql',['postgresql://adm006_owner:adm006-disposable-owner@127.0.0.1:55418/adm006_browser','-X','-v','ON_ERROR_STOP=1','-c', "DO $$ BEGIN IF current_database()<>'adm006_browser' OR current_user<>'adm006_owner' THEN RAISE EXCEPTION 'not disposable ADM006'; END IF; UPDATE parties SET kyc_status='approved',kyc_verified_at=now(),date_of_birth='1990-01-01',nationality_id=(SELECT id FROM countries WHERE iso2='IN'),residence_country_id=(SELECT id FROM countries WHERE iso2='IN') WHERE user_id=(SELECT id FROM users WHERE oidc_issuer='https://securetoken.google.com/adm-006-local' AND oidc_subject='broker'); IF NOT FOUND THEN RAISE EXCEPTION 'missing synthetic broker'; END IF; END $$;"],{stdio:'inherit'});
const settings=(await call('owner','/staff/settings')).items;
const exposure=settings.find(x=>x.key==='manager.default_exposure_limit');
assert.ok(exposure);
await call('owner','/staff/settings/manager-default-exposure','PATCH',{version:exposure.version,exposureLimitCents:'50000000',reason:'Synthetic ADM006 default'});
const trading=await call('broker','/me/documents','POST',{documentType:'trading_profile',mimeType:'application/pdf',filename:'synthetic-trade.pdf',base64:Buffer.from('%PDF-1.4\nSynthetic ADM006 trading profile\n%%EOF\n').toString('base64')},201);
const brokerDraft=await call('broker','/me/applications','POST',{applicationType:'manager_registration'},201);
const brokerReview=await call('broker','/me/manager-applications/'+brokerDraft.id+'/submit','POST',{version:brokerDraft.version,tradingName:'ADM006 Individual Trader',registrationCountryId:country,activities:'Synthetic export goods',yearsOfExperience:5,previousShipmentCount:10,documentVersionId:trading.documentVersionId,acknowledged:true});
records.brokerReview={id:brokerReview.approvalRequestId,docs:[trading.documentVersionId]};
writeFileSync(new URL('./.state/records.json',import.meta.url),JSON.stringify(records),{mode:0o600,flag:'wx'});
