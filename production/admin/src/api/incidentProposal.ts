import {request} from './client';
import {uuid} from './overrun';
import type {paths} from './schema';
type Body=paths['/api/v1/shipments/{id}/incidents']['post']['requestBody']['content']['application/json'];
export type IncidentKind=Body['kind'];
export type Outcome=NonNullable<Body['proposedOutcome']>;
export type IncidentIntent={key:string;shipmentId:string;body:Body};
const id=(v:unknown):v is string=>typeof v==='string'&&uuid(v);
const object=(v:unknown):v is Record<string,unknown>=>!!v&&typeof v==='object'&&!Array.isArray(v);
export function decodeIncidentIntent(v:unknown,shipmentId:string):IncidentIntent{
 if(!object(v)||!id(shipmentId)||v.shipmentId!==shipmentId||!id(v.key)||!object(v.body))throw Error('Invalid saved incident');
 const b=v.body,k=b.kind,o=b.proposedOutcome;
 if(!['delay','lost','seized','rejected','unpaid'].includes(String(k))||typeof k!=='string'||(k==='delay'?o!==undefined:o!=='write_off'&&o!=='resale')||!id(b.documentVersionId)||typeof b.reason!=='string'||!b.reason||b.reason!==b.reason.trim()||b.reason.length>1000)throw Error('Invalid incident proposal');
 return {key:v.key,shipmentId,body:{kind:k as IncidentKind,...(k==='delay'?{}:{proposedOutcome:o as Outcome}),reason:b.reason,documentVersionId:b.documentVersionId}};
}
export function buildIncidentIntent(shipmentId:string,key:string,kind:IncidentKind,outcome:Outcome|undefined,reason:string,doc:string){
 return decodeIncidentIntent({shipmentId,key,body:{kind,...(outcome?{proposedOutcome:outcome}:{}),reason:reason.trim(),documentVersionId:doc.trim()}},shipmentId);
}
export async function proposeIncident(intent:IncidentIntent){
 const x=decodeIncidentIntent(intent,intent.shipmentId),r=await request<unknown>('POST',`/api/v1/shipments/${x.shipmentId}/incidents`,x.body,x.key);
 if(!object(r)||!id(r.id)||typeof r.status!=='string'||typeof r.version!=='number'||!Number.isSafeInteger(r.version)||r.version<1||typeof r.replayed!=='boolean'||(!r.replayed&&(r.status!=='reported'||r.version!==1)))throw Error('Unrecognized incident receipt; recover exact proposal');
 return {id:r.id,status:r.status,version:r.version,replayed:r.replayed};
}
