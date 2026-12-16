/** Dedicated local engineering journal. Not a production outbox or delivery proof.
 * Durable reservation before dispatch; ambiguous reservations are never automatically replayed.
 * Requires an owner-private directory on a filesystem supporting atomic hard links and fsync.
 */
import {openSync,closeSync,writeFileSync,readFileSync,fsyncSync,linkSync,unlinkSync,lstatSync,fstatSync,opendirSync,constants} from 'node:fs';
import {join} from 'node:path';
import {randomUUID} from 'node:crypto';
const check=(ok,code)=>{if(!ok)throw Error(code)};
const id=v=>typeof v==='string'&&/^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$/.test(v);
const hash=v=>typeof v==='string'&&/^[a-f0-9]{64}$/.test(v);
export function createLocalAlertJournal(directory,{maxEntries=10000,maxBytes=268435456}={}){
 check(Number.isSafeInteger(maxEntries)&&maxEntries>=1&&maxEntries<=100000,'JOURNAL_CAPACITY_POLICY');
 check(Number.isSafeInteger(maxBytes)&&maxBytes>=8192&&maxBytes<=2147483648,'JOURNAL_BYTE_POLICY');
 const root=lstatSync(directory);
 check(root.isDirectory()&&!root.isSymbolicLink()&&(root.mode&0o777)===0o700&&root.uid===process.getuid(),'JOURNAL_DIRECTORY');
 const verifyRoot=()=>{const s=lstatSync(directory);check(s.isDirectory()&&s.dev===root.dev&&s.ino===root.ino&&(s.mode&0o777)===0o700&&s.uid===root.uid,'JOURNAL_DIRECTORY');};
 function syncDirectory(){const fd=openSync(directory,constants.O_RDONLY|constants.O_DIRECTORY|constants.O_NOFOLLOW);try{const s=fstatSync(fd);check(s.dev===root.dev&&s.ino===root.ino,'JOURNAL_DIRECTORY');fsyncSync(fd);}finally{closeSync(fd);}}
 function read(name){
  verifyRoot();let fd;
  try{fd=openSync(join(directory,name),constants.O_RDONLY|constants.O_NOFOLLOW|constants.O_NONBLOCK);}catch(e){if(e.code==='ENOENT')return null;throw Error('JOURNAL_READ');}
  try{const s=fstatSync(fd);check(s.isFile()&&s.uid===root.uid&&(s.mode&0o777)===0o600&&s.size>0&&s.size<=8192,'JOURNAL_RECORD');return JSON.parse(readFileSync(fd,'utf8'));}catch{throw Error('JOURNAL_RECORD');}finally{closeSync(fd);}
 }
 // Serialize new claims with a durable exclusive lock. A crashed lock requires operator review.
 function admission(fn){
  verifyRoot();const lock=join(directory,'.admission-lock');let fd;
  try{fd=openSync(lock,constants.O_WRONLY|constants.O_CREAT|constants.O_EXCL|constants.O_NOFOLLOW,0o600);}catch(err){if(err.code==='EEXIST')return false;throw Error('JOURNAL_ADMISSION');}
  try{fsyncSync(fd);syncDirectory();return fn();}finally{closeSync(fd);unlinkSync(lock);syncDirectory();}
 }
 // Bound admitted identities; each identity has at most three permanent records.
 function checkCapacity(){
  verifyRoot();const d=opendirSync(directory);let n=0;
  try{let entry;while((entry=d.readSync())){if(entry.name==='.admission-lock')continue;if(entry.name.endsWith('.claim')){n++;check(n<maxEntries,'JOURNAL_CAPACITY');}else if(!/^([a-f0-9-]{36}\.(done|receipt)|\.[a-f0-9-]{36}\.tmp)$/.test(entry.name))throw Error('JOURNAL_RECORD');}}finally{d.closeSync();}
 }
 function checkBytes(extra){
  verifyRoot();const d=opendirSync(directory);let total=0,count=0;
  try{let entry;while((entry=d.readSync())){
   check(++count<=maxEntries*3+2,'JOURNAL_BYTE_CAPACITY');
   const st=lstatSync(join(directory,entry.name));
   check(st.isFile()&&!st.isSymbolicLink()&&st.uid===root.uid&&(st.mode&0o777)===0o600&&st.size<=8192,'JOURNAL_RECORD');
   total+=st.size;check(total+extra<=maxBytes,'JOURNAL_BYTE_CAPACITY');
  }}finally{d.closeSync();}
  check(total+extra<=maxBytes,'JOURNAL_BYTE_CAPACITY');
 }
 function publish(name,record){
  const bytes=Buffer.byteLength(JSON.stringify(record));
  check(bytes<=8192,'JOURNAL_RECORD');
  // All callers hold the same exclusive admission lock; account for transient hard link too.
  checkBytes(bytes*2);
  verifyRoot();const temp=join(directory,'.'+randomUUID()+'.tmp');let fd,created=false;
  try{fd=openSync(temp,constants.O_WRONLY|constants.O_CREAT|constants.O_EXCL|constants.O_NOFOLLOW,0o600);created=true;writeFileSync(fd,JSON.stringify(record));fsyncSync(fd);closeSync(fd);fd=undefined;
   try{linkSync(temp,join(directory,name));}catch(e){if(e.code==='EEXIST')return false;throw Error('JOURNAL_WRITE');}
   syncDirectory();return true;
  }finally{if(fd!==undefined)closeSync(fd);if(created)unlinkSync(temp);}
 }
 function status(alertId,key){
  check(id(alertId)&&hash(key),'JOURNAL_IDENTITY');
  const claim=read(alertId+'.claim'),done=read(alertId+'.done');
  if(!claim){check(!done,'JOURNAL_RECORD');return 'new';}
  check(claim.format==='a09-local-claim-v1'&&claim.alertId===alertId&&claim.key===key&&Object.keys(claim).length===3,'JOURNAL_BINDING');
  if(!done)return 'ambiguous';
  check(done.format==='a09-local-done-v1'&&done.alertId===alertId&&done.key===key&&Object.keys(done).length===3,'JOURNAL_BINDING');
  return 'recorded_receipt';
 }
 return {
  status,
  reserve(alertId,key){
   if(status(alertId,key)!=='new')return false;
   return admission(()=>{
    if(status(alertId,key)!=='new')return false;
    checkCapacity();
    const won=publish(alertId+'.claim',{format:'a09-local-claim-v1',alertId,key});
    if(!won)status(alertId,key);
    return won;
   });
  },
  storeAuthenticatedReceipt(alertId,key,receipt){
   check(admission(()=>{check(status(alertId,key)!=='new','JOURNAL_STATE');return publish(alertId+'.receipt',{format:'a09-local-receipt-v1',alertId,key,receipt});}),'JOURNAL_STATE');
  },
  readAuthenticatedReceipt(alertId,key){
   check(status(alertId,key)!=='new','JOURNAL_STATE');
   const saved=read(alertId+'.receipt');if(!saved)return null;
   check(saved.format==='a09-local-receipt-v1'&&saved.alertId===alertId&&saved.key===key&&Object.keys(saved).length===4,'JOURNAL_BINDING');
   return saved.receipt;
  },
  recordVerifiedReceipt(alertId,key){
   check(admission(()=>{check(status(alertId,key)==='ambiguous','JOURNAL_STATE');return publish(alertId+'.done',{format:'a09-local-done-v1',alertId,key});}),'JOURNAL_STATE');
  }
 };
}
/** Wrap an existing authenticated delivery adapter. Never replay uncertain dispatches.
 * Local marker is not independently authenticated receipt evidence.
 */
export function withLocalAlertJournal(deliver,journal,{receiptArchive=null,wallNow=Date.now}={}){
 if(receiptArchive!==null&&typeof receiptArchive.reverify!=='function')throw Error('JOURNAL_ARCHIVE_POLICY');
 return async (alert,options)=>{
  const result=code=>({code,attempts:0,actualDeliveryVerified:false,productionReady:false});
  if(options?.signal?.aborted)return result('cancelled');
  const alertId=alert?.alertId,key=alert?.alertSha256;
  let state;
  try{state=journal.status(alertId,key);if(state==='recorded_receipt'){
    if(!receiptArchive)return result('journal_receipt_unverified');
    try{const verified=receiptArchive.reverify(alert,wallNow());if(verified?.receiptSignatureVerified!==true||verified?.configuredKeyLifecycleVerified!==true)return result('journal_receipt_unverified');return {...result('journal_receipt_recorded'),receiptSignatureVerified:true,configuredKeyLifecycleVerified:true};}catch{return result('journal_receipt_unverified');}
   }if(state!=='new'||!journal.reserve(alertId,key))return result('journal_ambiguous');}catch{return result('journal_unavailable');}
  let evidence;
  try{evidence=await deliver(alert,options);}catch{return result('journal_ambiguous');}
  if(evidence?.code==='receipt_verified'&&evidence.receiptSignatureVerified===true){
   try{if(receiptArchive){const verified=receiptArchive.reverify(alert,wallNow());if(verified?.receiptSignatureVerified!==true||verified?.configuredKeyLifecycleVerified!==true)return result('journal_ambiguous');}journal.recordVerifiedReceipt(alertId,key);}catch{return result('journal_ambiguous');}
  }
  return evidence;
 };
}
