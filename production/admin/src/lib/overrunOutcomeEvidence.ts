import {uuid,overrun,type RecoveryCommand,type Proposal,type OverrunAction} from '../api/overrun';
type Payload=Proposal|{version:number;action:OverrunAction;reason:string};
type Kind='proposal'|'decision';
const invalid=():never=>{throw Error('Committed overrun command evidence could not be verified; keep original intent unresolved');};
const record=(x:unknown):x is Record<string,unknown>=>!!x&&typeof x==='object'&&!Array.isArray(x);
function equalFlat(a:unknown,b:unknown,ignoreReplay=false):boolean {
 if(!record(a)||!record(b))return false;
 const keys=(o:Record<string,unknown>)=>Object.keys(o).filter(k=>!ignoreReplay||k!=='replayed').sort();
 const x=keys(a),y=keys(b);
 return x.length===y.length&&x.every((k,i)=>k===y[i]&&(a[k]===null||['string','number','boolean'].includes(typeof a[k]))&&a[k]===b[k]);
}
// The existing actor-scoped journal read exposes no command key. The prepare
// receipt binds the original key; this independent read verifies its exact ID,
// target, payload and immutable committed outcome. A missing bounded row is
// unresolved, never evidence that execution failed or permission to replay.
export function verifyOverrunCommand(rows:RecoveryCommand[],id:string,kind:Kind,target:string,payload:Payload):RecoveryCommand {
 if(!uuid(id)||!uuid(target)||!Array.isArray(rows)||rows.length>100)return invalid();
 const matches=rows.filter(r=>r.id===id),r=matches[0];
 if(matches.length!==1||!r||r.kind!==kind||r.target_id!==target||!equalFlat(r.payload,payload))return invalid();
 if(r.version===1&&r.outcome===null&&r.completed_at===null)return r;
 if(r.version!==2||!record(r.outcome)||typeof r.completed_at!=='string'||!Number.isFinite(Date.parse(r.completed_at))||typeof r.outcome.id!=='string'||!uuid(r.outcome.id)||typeof r.outcome.status!=='string'||!r.outcome.status||typeof r.outcome.version!=='number'||!Number.isSafeInteger(r.outcome.version)||r.outcome.version<1||typeof r.outcome.replayed!=='boolean')return invalid();
 if(r.outcome.status==='abandoned'){
  if(r.outcome.id!==id||r.outcome.version!==2||typeof r.outcome.reason!=='string'||!r.outcome.reason.trim())return invalid();
 }else if(typeof r.outcome.shortfallCents!=='string'||!/^\d+$/.test(r.outcome.shortfallCents)||kind==='decision'&&r.outcome.id!==target)return invalid();
 return r;
}
export function verifyOverrunOutcome(r:RecoveryCommand,receipt:unknown):void {
 if(r.version!==2||!r.outcome||!record(receipt)||typeof receipt.replayed!=='boolean'||!equalFlat(r.outcome,receipt,true))return invalid();
}
// Keep the existing prepare/run protocol. Never run an already terminal
// command; read again after a new run. No automatic retries or extra mutations.
export async function verifyAndRunOverrun(key:string,kind:Kind,target:string,payload:Payload,ensure:()=>void){
 ensure();
 const prepared=await overrun.prepare(key,kind,target,payload);ensure();
 if(!prepared||typeof prepared.id!=='string'||!uuid(prepared.id))return invalid();
 const first=verifyOverrunCommand((await overrun.commands(0)).items,prepared.id,kind,target,payload);ensure();
 if(first.outcome){
  if(prepared.outcome!==null)verifyOverrunOutcome(first,prepared.outcome);
  return first.outcome;
 }
 if(prepared.outcome!==null)return invalid();
 const receipt=await overrun.run(prepared.id);ensure();
 const committed=verifyOverrunCommand((await overrun.commands(0)).items,prepared.id,kind,target,payload);ensure();
 verifyOverrunOutcome(committed,receipt);
 return committed.outcome!;
}
