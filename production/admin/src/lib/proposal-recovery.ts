// Preserve an exact proposal command before sending it; never overwrite uncertainty.
import {draftKey,isDraftOwner} from './draftStorage.js';
type Store=Pick<Storage,'length'|'key'|'getItem'|'setItem'|'removeItem'>;
const key='configuration:proposal:pending';
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
function invalid():never{throw Error('Invalid or unresolved stored financial proposal');}
function record(v:unknown,keys:readonly string[]){if(!v||typeof v!=='object'||Array.isArray(v)||Object.getPrototypeOf(v)!==Object.prototype)return invalid();const r=v as Record<string,unknown>;if(Reflect.ownKeys(r).length!==keys.length||keys.some(k=>!Object.hasOwn(r,k)))return invalid();return r;}
function id(v:unknown){if(typeof v!=='string'||!uuid.test(v))return invalid();return v.toLowerCase();}
function integer(v:unknown,min:number,max:number){if(typeof v!=='number'||!Number.isInteger(v)||v<min||v>max)return invalid();return v;}
function decode(v:unknown){
 const r=record(v,['base','intent']),b=record(r.base,['id','revision','settings']),s=record(b.settings,['shareholderShareBps','waiverStandInBps','reserveShareBps']);
 const share=integer(s.shareholderShareBps,0,10000),waiver=integer(s.waiverStandInBps,1,10000),reserve=integer(s.reserveShareBps,0,10000);
 if(share+reserve!==10000)return invalid();
 const base={id:id(b.id),revision:integer(b.revision,1,2147483647),settings:{shareholderShareBps:share,waiverStandInBps:waiver,reserveShareBps:reserve}};
 const i=record(r.intent,['requestId','baseId','baseRevision','changes','reason','supersedesId']);
 if(id(i.baseId)!==base.id||i.baseRevision!==base.revision||typeof i.reason!=='string'||!i.reason.trim()||i.reason!==i.reason.trim()||i.reason.length>1000)return invalid();
 if(!i.changes||typeof i.changes!=='object'||Array.isArray(i.changes)||Object.getPrototypeOf(i.changes)!==Object.prototype)return invalid();
 const c=i.changes as Record<string,unknown>,changes:Partial<Record<'shareholderShareBps'|'waiverStandInBps',number>>={};
 if(Reflect.ownKeys(c).some(k=>k!=='shareholderShareBps'&&k!=='waiverStandInBps')||!Object.keys(c).length)return invalid();
 if(Object.hasOwn(c,'shareholderShareBps')){changes.shareholderShareBps=integer(c.shareholderShareBps,0,10000);if(changes.shareholderShareBps===share)return invalid();}
 if(Object.hasOwn(c,'waiverStandInBps')){changes.waiverStandInBps=integer(c.waiverStandInBps,1,10000);if(changes.waiverStandInBps===waiver)return invalid();}
 return {base,intent:{requestId:id(i.requestId),baseId:base.id,baseRevision:base.revision,changes,reason:i.reason,supersedesId:i.supersedesId===null?null:id(i.supersedesId)}};
}
export type PendingProposal=ReturnType<typeof decode>;
function assertOwner(storage:Store,owner:string){if(!isDraftOwner(storage,owner))throw Error('Financial proposal session changed');}
export function loadPendingProposal(storage:Store,owner:string):PendingProposal|null{assertOwner(storage,owner);const raw=storage.getItem(draftKey(owner,key));return raw===null?null:decode(JSON.parse(raw));}
export function savePendingProposal(storage:Store,owner:string,value:PendingProposal){
 assertOwner(storage,owner);const next=decode(value),existing=loadPendingProposal(storage,owner);
 if(existing&&JSON.stringify(existing)!==JSON.stringify(next))return invalid();
 const encoded=JSON.stringify(next);storage.setItem(draftKey(owner,key),encoded);
 if(storage.getItem(draftKey(owner,key))!==encoded)return invalid();
 return next;
}
// Clear only the exact request after a successfully decoded server receipt.
export function clearRecordedProposal(storage:Store,owner:string,value:PendingProposal){
 const existing=loadPendingProposal(storage,owner);if(!existing||JSON.stringify(existing)!==JSON.stringify(decode(value)))return invalid();
 storage.removeItem(draftKey(owner,key));if(storage.getItem(draftKey(owner,key))!==null)return invalid();
}
