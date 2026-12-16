import {test} from 'node:test';
import assert from 'node:assert/strict';
import {mkdtempSync,mkdirSync,rmSync,writeFileSync,existsSync,renameSync,symlinkSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {inspectAbandonedAdmissionLock,recoverAbandonedAdmissionLock} from '../scripts/a09-journal-recovery.mjs';
import {createLocalAlertJournal} from '../scripts/a09-alert-journal.mjs';
function fixture(t){
 const root=mkdtempSync(join(tmpdir(),'a09-lock-recovery-'));t.after(()=>rmSync(root,{recursive:true,force:true}));
 const directory=join(root,'journal'),evidenceDirectory=join(root,'evidence');mkdirSync(directory,{mode:0o700});mkdirSync(evidenceDirectory,{mode:0o700});
 const j=createLocalAlertJournal(directory),id='12345678-1234-1234-1234-123456789abc',key='a'.repeat(64);j.reserve(id,key);
 const lock=join(directory,'.admission-lock');writeFileSync(lock,'',{mode:0o600});
 const options={directory,evidenceDirectory,expectedLock:inspectAbandonedAdmissionLock(directory),approvalId:'synthetic-review-1',confirmWritersStopped:true};
 return {j,id,key,lock,options};
}
test('a09 offline recovery retains exact lock and preserves ambiguous reservation',t=>{
 const f=fixture(t),e=recoverAbandonedAdmissionLock(f.options);
 assert.equal(e.lockRetained,true);assert.equal(e.redispatchAuthorized,false);assert.equal(e.writerQuiescenceIndependentlyVerified,false);
 assert.equal(existsSync(f.lock),false);assert.equal(existsSync(join(f.options.evidenceDirectory,'admission-lock-synthetic-review-1')),true);
 assert.equal(f.j.status(f.id,f.key),'ambiguous');assert.equal(f.j.reserve(f.id,f.key),false);
 assert.equal(f.j.reserve('22345678-1234-1234-1234-123456789abc',f.key),true);
});
test('a09 offline recovery rejects absent approval or quiescence confirmation',t=>{
 const f=fixture(t);
 for(const change of [{approvalId:''},{confirmWritersStopped:false}])assert.throws(()=>recoverAbandonedAdmissionLock({...f.options,...change}),/RECOVERY_APPROVAL/);
 assert.equal(existsSync(f.lock),true);
});
test('a09 offline recovery rejects replaced lock and symbolic link',t=>{
 const f=fixture(t);renameSync(f.lock,f.lock+'.old');writeFileSync(f.lock,'',{mode:0o600});
 assert.throws(()=>recoverAbandonedAdmissionLock(f.options),/RECOVERY_LOCK_CHANGED/);
 rmSync(f.lock);symlinkSync(f.lock+'.old',f.lock);assert.throws(()=>inspectAbandonedAdmissionLock(f.options.directory),/RECOVERY_LOCK/);
});
test('a09 offline recovery refuses evidence overwrite and preserves lock',t=>{
 const f=fixture(t);writeFileSync(join(f.options.evidenceDirectory,'admission-lock-synthetic-review-1'),'existing',{mode:0o600});
 assert.throws(()=>recoverAbandonedAdmissionLock(f.options));assert.equal(existsSync(f.lock),true);
});
