import test from 'node:test';
import assert from 'node:assert/strict';
import {mkdtemp,writeFile,rm} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {evidenceStore} from '../dist/kyc-evidence.js';
import {buildApp} from '../dist/app.js';

test('missing or damaged evidence files report why',async()=>{
 const dir=await mkdtemp(join(tmpdir(),'evidence-'));
 try{
  const store=evidenceStore({KYC_STORAGE_DIR:dir,KYC_ENCRYPTION_KEY_HEX:'ab'.repeat(32),KYC_ENCRYPTION_KEY_ID:'k',KYC_CLAMSCAN_PATH:'/bin/true'});
  const id='a'.repeat(64);
  await assert.rejects(store.read(id,'k','0'),{statusCode:503,code:'evidence_missing'});
  await writeFile(join(dir,id),Buffer.alloc(64));
  await assert.rejects(store.read(id,'k','0'),{statusCode:503,code:'evidence_corrupt'});
 }finally{await rm(dir,{recursive:true,force:true})}
});

test('a manager application can be rejected when its snapshot cannot be decrypted',async()=>{
 const config={databaseUrl:'',issuer:'https://id.example.invalid/',audience:'test',jwksUrl:'https://id.example.invalid/jwks',port:8080,swagger:false};
 const actorRow={id:'u',account_type:'staff',permissions:['application.approve','application.review']};
 const review={version:1,submitted_by:'other',requested_by:'other',submitted_data_encrypted:'00'.repeat(40),encryption_key_id:'retired',content_hash:'0'};
 const query=async sql=>{
  if(sql.includes('staff_application_review'))return {rows:[{result:{...review}}]};
  if(sql.includes('manager_decide_registration'))return {rows:[{result:{status:'rejected',version:2,managerActivated:false,exposureLimitCents:null}}]};
  if(/^(BEGIN|COMMIT|ROLLBACK)/.test(sql))return {rows:[]};
  return {rows:[actorRow],rowCount:1};
 };
 const app=await buildApp(config,{query,connect:async()=>({query,release(){}})},async()=>({issuer:config.issuer,subject:'s'}));
 try{
  const decide=payload=>app.inject({method:'POST',url:'/api/v1/staff/manager-applications/00000000-0000-0000-0000-000000000000/decision',headers:{authorization:'Bearer x'},payload});
  const rejected=await decide({version:1,action:'reject',reason:'Unreadable'});
  assert.equal(rejected.statusCode,200,rejected.body);
  assert.equal((await decide({version:1,action:'approve'})).statusCode,503);
 }finally{await app.close()}
});
