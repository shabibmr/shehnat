import {request} from './client';
import type {paths} from './schema';
import {uuid} from './overrun';
type Proposal=paths['/api/v1/shipments/{id}/amendments']['post']['requestBody']['content']['application/json'];
export type ProposalKind='duration'|'assigned_user'|'skip';
export type Intent={key:string;shipmentId:string;body:Proposal};
const validRevision=(v:unknown):v is number=>typeof v==='number'&&Number.isSafeInteger(v)&&v>=0&&v<=2147483647;
const record=(v:unknown):v is Record<string,unknown>=>!!v&&typeof v==='object'&&!Array.isArray(v);
const validId=(v:unknown):v is string=>typeof v==='string'&&uuid(v);
const reasonOk=(v:unknown):v is string=>typeof v==='string'&&v.trim()===v&&v.length>0&&v.length<=1000;
export function decodeIntent(v:unknown,shipmentId:string):Intent{
 if(!record(v)||!validId(v.key)||!validId(shipmentId)||v.shipmentId!==shipmentId||!record(v.body))throw Error('Invalid saved amendment proposal');
 const b=v.body;
 if(!validId(b.stepId)||!validId(b.documentVersionId)||!validRevision(b.planRevision)||!validRevision(b.executionVersion)||!reasonOk(b.reason))throw Error('Invalid amendment proposal');
 const k=b.kind,x=b.value;
 if(!(k==='duration'&&validRevision(x)&&x<=365||k==='assigned_user'&&(x===null||validId(x))||k==='skip'&&x===null&&b.executionVersion>0))throw Error('Invalid amendment value');
 return {key:v.key,shipmentId,body:{stepId:b.stepId,documentVersionId:b.documentVersionId,planRevision:b.planRevision,executionVersion:b.executionVersion,reason:b.reason,kind:k as ProposalKind,value:x as number|string|null}};
}
export function buildIntent(shipmentId:string,key:string,stepId:string,planRevision:number,executionVersion:number,kind:ProposalKind,value:string,reason:string,documentVersionId:string):Intent{
 const raw=value.trim();
 if(kind==='duration'&&!/^\d{1,3}$/.test(raw))throw Error('Enter a whole duration in days');
 return decodeIntent({key,shipmentId,body:{stepId,planRevision,executionVersion,kind,value:kind==='duration'?Number(raw):kind==='skip'?null:raw||null,reason:reason.trim(),documentVersionId:documentVersionId.trim()}},shipmentId);
}
export async function submitAmendment(intent:Intent){
 const x=decodeIntent(intent,intent.shipmentId);
 const result=await request<unknown>('POST',`/api/v1/shipments/${x.shipmentId}/amendments`,x.body,x.key);
 if(!record(result)||!validId(result.id)||!validRevision(result.version)||result.version<1||typeof result.status!=='string'||typeof result.replayed!=='boolean')throw Error('Unrecognized amendment receipt; recover with the same request key');
 return {id:result.id,version:result.version,status:result.status,replayed:result.replayed};
}
type IncidentOperation=paths['/api/v1/staff/shipment-incidents/{id}/decision']['post'];
export type IncidentAction=IncidentOperation['requestBody']['content']['application/json']['action'];
export function incidentActions(status:string,kind:string,authorized:boolean):IncidentAction[]{
 if(!authorized)return [];
 if(status==='reported')return kind==='delay'?['review','reject','resolve']:['review','reject'];
 return status==='reviewed'&&kind==='delay'?['resolve']:[];
}
export async function decideIncident(id:string,body:IncidentOperation['requestBody']['content']['application/json']){
 if(!validId(id)||!validRevision(body.version)||body.version<1||!reasonOk(body.reason))throw Error('Invalid incident decision');
 const result=await request<IncidentOperation['responses'][200]['content']['application/json']>('POST',`/api/v1/staff/shipment-incidents/${id}/decision`,body);
 if(result.id!==id||!validRevision(result.version)||result.version!==body.version+1||typeof result.replayed!=='boolean'||(result.financialExecutionAuthorized!==undefined&&result.financialExecutionAuthorized!==false))throw Error('Unrecognized incident decision receipt');
 return result;
}
