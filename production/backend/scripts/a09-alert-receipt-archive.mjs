/** Local signed receipt archive. Reverification uses current externally supplied trust.
 * Does not authorize redispatch, prove actual provider delivery, or resolve production outbox state.
 */
import {createEvidenceTrustPolicy} from './a09-trust-lifecycle.mjs';
const check=(ok,code)=>{if(!ok)throw Error(code)};
const ms=v=>Number.isSafeInteger(v)&&v>=0;
const exact=(o,keys)=>o!==null&&typeof o==='object'&&Object.keys(o).length===keys.length&&keys.every(k=>Object.hasOwn(o,k));
export function createAlertReceiptArchive({journal,trustEntries,destinationId,maxReceiptAgeMs=86400000}){
 check(typeof destinationId==='string'&&/^[a-f0-9]{32}$/.test(destinationId)&&ms(maxReceiptAgeMs)&&maxReceiptAgeMs>0&&maxReceiptAgeMs<=86400000,'ARCHIVE_POLICY');
 const trust=createEvidenceTrustPolicy(trustEntries);
 function verify(alert,receipt,now){
  check(ms(now)&&ms(alert.createdAtMs)&&alert.destinationId===destinationId&&typeof alert.alertId==='string'&&typeof alert.alertSha256==='string','ARCHIVE_ALERT');
  check(exact(receipt,['record','envelope','keyFingerprint'])&&exact(receipt.envelope,['payload','signature']),'ARCHIVE_RECEIPT');
  const {record,envelope,keyFingerprint}=receipt;
  check(typeof envelope.payload==='string'&&envelope.payload.length<=4096&&typeof envelope.signature==='string'&&envelope.signature.length<=128&&typeof keyFingerprint==='string'&&/^[a-f0-9]{64}$/.test(keyFingerprint),'ARCHIVE_RECEIPT');
  check(exact(record,['format','alertId','destinationId','alertSha256','status','receivedAtMs']),'ARCHIVE_RECORD');
  const verified=trust.authenticate({kind:'alert-receipt',record,envelope,keyFingerprint,nowMs:now});
  const signed=JSON.parse(Buffer.from(envelope.payload,'base64url').toString('utf8')).record;
  check(signed.format==='shehnat-a09-alert-receipt-v1'&&signed.alertId===alert.alertId&&signed.destinationId===destinationId&&signed.alertSha256===alert.alertSha256&&signed.status==='accepted','ARCHIVE_BINDING');
  check(ms(signed.receivedAtMs)&&signed.receivedAtMs>=alert.createdAtMs&&signed.receivedAtMs<=now&&now-signed.receivedAtMs<=maxReceiptAgeMs,'ARCHIVE_TIME');
  return {receiptSignatureVerified:true,configuredKeyLifecycleVerified:verified.configuredKeyLifecycleVerified,reportedAcceptanceVerified:true,actualDeliveryVerified:false,productionReady:false};
 }
 return {
  persist(alert,receipt,now){
   const result=verify(alert,receipt,now);
   journal.storeAuthenticatedReceipt(alert.alertId,alert.alertSha256,receipt);
   return result;
  },
  // Reconciliation is local evidence only: never dispatch or alter financial state.
  reconcileRecordedReceipt(alert,now){
   const evidence=this.reverify(alert,now);
   const state=journal.status(alert.alertId,alert.alertSha256);
   if(state==='ambiguous')journal.recordVerifiedReceipt(alert.alertId,alert.alertSha256);
   else check(state==='recorded_receipt','ARCHIVE_STATE');
   return {...evidence,localReceiptRecorded:true,redispatchAuthorized:false};
  },
  reverify(alert,now){
   const receipt=journal.readAuthenticatedReceipt(alert.alertId,alert.alertSha256);
   check(receipt,'ARCHIVE_MISSING');
   return verify(alert,receipt,now);
  }
 };
}
