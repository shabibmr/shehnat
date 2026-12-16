/** Offline operator recovery. Never call while any journal writer can run.
 * Approval and exclusive maintenance are externally established prerequisites.
 * This module does not prove process quiescence or grant operator authority.
 */
import {openSync,closeSync,fstatSync,lstatSync,fsyncSync,linkSync,unlinkSync,constants} from 'node:fs';
import {join} from 'node:path';
const check=(ok,code)=>{if(!ok)throw Error(code)};
const identity=s=>({device:String(s.dev),inode:String(s.ino),ctimeNs:String(s.ctimeNs),size:String(s.size)});
const same=(a,b)=>a&&b&&['device','inode','ctimeNs','size'].every(k=>typeof a[k]==='string'&&a[k]===b[k]);
function rootFd(directory){
 const fd=openSync(directory,constants.O_RDONLY|constants.O_DIRECTORY|constants.O_NOFOLLOW);
 try{const s=fstatSync(fd);check(s.isDirectory()&&s.uid===process.getuid()&&(s.mode&0o777)===0o700,'RECOVERY_DIRECTORY');return fd;}catch(e){closeSync(fd);throw e;}
}
function lockInfo(path){
 const s=lstatSync(path,{bigint:true});
 check(s.isFile()&&!s.isSymbolicLink()&&s.uid===BigInt(process.getuid())&&(s.mode&0o777n)===0o600n&&s.size===0n&&s.nlink===1n,'RECOVERY_LOCK');
 return identity(s);
}
export function inspectAbandonedAdmissionLock(directory){
 const fd=rootFd(directory);
 try{return lockInfo(join(directory,'.admission-lock'));}finally{closeSync(fd);}
}
export function recoverAbandonedAdmissionLock({directory,evidenceDirectory,expectedLock,approvalId,confirmWritersStopped}){
 check(typeof approvalId==='string'&&/^[A-Za-z0-9_-]{1,80}$/.test(approvalId)&&confirmWritersStopped===true,'RECOVERY_APPROVAL');
 const fd=rootFd(directory);let evidenceFd;
 try{
  evidenceFd=rootFd(evidenceDirectory);
  const a=fstatSync(fd),b=fstatSync(evidenceFd);
  check(a.dev===b.dev&&a.ino!==b.ino,'RECOVERY_EVIDENCE_DIRECTORY');
  const lock=join(directory,'.admission-lock'),saved=join(evidenceDirectory,'admission-lock-'+approvalId);
  check(same(lockInfo(lock),expectedLock),'RECOVERY_LOCK_CHANGED');
  // Retain the exact inode before removal. Exclusive offline maintenance is mandatory.
  linkSync(lock,saved);fsyncSync(evidenceFd);
  const current=lstatSync(lock,{bigint:true}),retained=lstatSync(saved,{bigint:true});
  check(current.dev===retained.dev&&current.ino===retained.ino&&String(current.dev)===expectedLock.device&&String(current.ino)===expectedLock.inode&&current.nlink===2n&&current.size===0n,'RECOVERY_LOCK_CHANGED');
  unlinkSync(lock);fsyncSync(fd);
  return {format:'shehnat-a09-journal-lock-recovery-v1',approvalId,lockRetained:true,lockRemoved:true,writerQuiescenceIndependentlyVerified:false,redispatchAuthorized:false,productionReady:false};
 }finally{if(evidenceFd!==undefined)closeSync(evidenceFd);closeSync(fd);}
}
