import {request} from './client';
import type {paths} from './schema';
import {uuid} from './overrun';
type Proposal=paths['/api/v1/shipments/{id}/amendments']['post']['requestBody']['content']['application/json'];
export type ProposalKind=Proposal['kind'];
export type AddedStep={id:string;name:string;ownerKind:'manager'|'operations';durationDays:number;stage:number;costCents:string;verificationRequired:boolean;requiredDocuments:string[]};
export type Intent={key:string;shipmentId:string;body:Proposal};
const validRevision=(v:unknown):v is number=>typeof v==='number'&&Number.isSafeInteger(v)&&v>=0&&v<=2147483647;
const record=(v:unknown):v is Record<string,unknown>=>!!v&&typeof v==='object'&&!Array.isArray(v);
const validId=(v:unknown):v is string=>typeof v==='string'&&uuid(v);
const bounded=(v:unknown,min:number,max:number):v is number=>typeof v==='number'&&Number.isSafeInteger(v)&&v>=min&&v<=max;
const costOk=(v:unknown):v is string=>typeof v==='string'&&/^(0|[1-9][0-9]{0,9})$/.test(v)&&BigInt(v)<=1000000000n;
const ownerOk=(v:unknown)=>v==='manager'||v==='operations';
function addedStepOk(v:unknown):v is AddedStep{
 if(!record(v)||Object.keys(v).sort().join(',')!=='costCents,durationDays,id,name,ownerKind,requiredDocuments,stage,verificationRequired')return false;
 return validId(v.id)&&typeof v.name==='string'&&v.name.trim()===v.name&&v.name.length>=1&&v.name.length<=200&&ownerOk(v.ownerKind)&&bounded(v.durationDays,0,365)&&bounded(v.stage,1,5)&&costOk(v.costCents)&&typeof v.verificationRequired==='boolean'&&Array.isArray(v.requiredDocuments)&&v.requiredDocuments.length<=20&&v.requiredDocuments.every(x=>typeof x==='string'&&x.trim()===x&&x.length>=1&&x.length<=100)&&new Set(v.requiredDocuments).size===v.requiredDocuments.length;
}
const reasonOk=(v:unknown):v is string=>typeof v==='string'&&v.trim()===v&&v.length>0&&v.length<=1000;
export function decodeIntent(v:unknown,shipmentId:string):Intent{
 if(!record(v)||!validId(v.key)||!validId(shipmentId)||v.shipmentId!==shipmentId||!record(v.body))throw Error('Invalid saved amendment proposal');
 const b=v.body;
 if(!validId(b.stepId)||!validId(b.documentVersionId)||!validRevision(b.planRevision)||!validRevision(b.executionVersion)||!reasonOk(b.reason))throw Error('Invalid amendment proposal');
 const k=b.kind,x=b.value;
 if(!(k==='duration'&&bounded(x,0,365)||k==='assigned_user'&&(x===null||validId(x))||k==='skip'&&x===null&&b.executionVersion>0||k==='remove'&&x===null||k==='owner'&&ownerOk(x)||k==='reorder'&&bounded(x,1,999)||k==='stage'&&bounded(x,1,5)||k==='cost'&&costOk(x)||k==='add'&&addedStepOk(x)&&x.id!==b.stepId))throw Error('Invalid amendment value');
 return {key:v.key,shipmentId,body:{stepId:b.stepId,documentVersionId:b.documentVersionId,planRevision:b.planRevision,executionVersion:b.executionVersion,reason:b.reason,kind:k as ProposalKind,value:x as Proposal['value']}};
}
export function buildIntent(shipmentId:string,key:string,stepId:string,planRevision:number,executionVersion:number,kind:ProposalKind,value:string|AddedStep,reason:string,documentVersionId:string):Intent{
 const raw=typeof value==='string'?value.trim():'';
 if(['duration','stage','reorder'].includes(kind)&&!/^\d{1,3}$/.test(raw))throw Error('Enter a whole number');
 const normalized=kind==='add'?value:kind==='duration'||kind==='stage'||kind==='reorder'?Number(raw):kind==='skip'||kind==='remove'?null:raw||null;
 return decodeIntent({key,shipmentId,body:{stepId,planRevision,executionVersion,kind,value:normalized,reason:reason.trim(),documentVersionId:documentVersionId.trim()}},shipmentId);
}
export async function submitAmendment(intent:Intent){
 const x=decodeIntent(intent,intent.shipmentId);
 const result=await request<unknown>('POST',`/api/v1/shipments/${x.shipmentId}/amendments`,x.body,x.key);
 if(!record(result)||!validId(result.id)||!validRevision(result.version)||result.version<1||typeof result.status!=='string'||typeof result.replayed!=='boolean'||(!result.replayed&&(result.status!=='proposed'||result.version!==1)))throw Error('Unrecognized amendment receipt; recover with the same request key');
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
 if(!validId(id)||!validRevision(body.version)||body.version<1||!reasonOk(body.reason)||!['review','reject','resolve'].includes(body.action))throw Error('Invalid incident decision');
 const result=await request<IncidentOperation['responses'][200]['content']['application/json']>('POST',`/api/v1/staff/shipment-incidents/${id}/decision`,body);
 const expected=body.action==='review'?'reviewed':body.action==='reject'?'rejected':'resolved';
 if(result.id!==id||!validRevision(result.version)||result.version!==body.version+1||result.status!==expected||typeof result.replayed!=='boolean'||(result.financialExecutionAuthorized!==undefined&&result.financialExecutionAuthorized!==false))throw Error('Unrecognized incident decision receipt');
 return result;
}

type AmendmentDecisionOperation=paths['/api/v1/staff/shipment-amendments/{id}/decision']['post'];
export type AmendmentAction=AmendmentDecisionOperation['requestBody']['content']['application/json']['action'];
type ReviewItem={status:string;changesCost:boolean;version:number;baseRevision:number;reviewerId:string|null};
export function amendmentActions(item:ReviewItem,actorId:string,reviewer:boolean,finance:boolean,gate:boolean,planRevision:number):AmendmentAction[]{
 if(item.version<1||!validRevision(item.version)||!['proposed','reviewed'].includes(item.status))return [];
 const result:AmendmentAction[]=reviewer?['reject','cancel']:[];
 if(!gate||item.baseRevision!==planRevision)return result;
 if(item.status==='proposed'&&reviewer)result.unshift('approve');
 if(item.status==='reviewed'&&item.changesCost&&finance&&item.reviewerId!==null&&item.reviewerId!==actorId)result.unshift('finance_approve');
 return result;
}
export async function decideAmendment(id:string,body:AmendmentDecisionOperation['requestBody']['content']['application/json'],changesCost:boolean){
 if(!validId(id)||!validRevision(body.version)||body.version<1||!reasonOk(body.reason)||!['approve','finance_approve','reject','cancel'].includes(body.action)||body.action==='finance_approve'&&!changesCost)throw Error('Invalid amendment decision');
 const result=await request<AmendmentDecisionOperation['responses'][200]['content']['application/json']>('POST',`/api/v1/staff/shipment-amendments/${id}/decision`,body);
 const expected=body.action==='approve'?(changesCost?'reviewed':'applied'):body.action==='finance_approve'?'applied':body.action==='reject'?'rejected':'cancelled';
 if(result.id!==id||result.version!==body.version+1||result.status!==expected||typeof result.replayed!=='boolean')throw Error('Unrecognized amendment decision receipt; refresh before retry');
 return result;
}

type ResaleOperation=paths['/api/v1/staff/shipment-incidents/{id}/resale-preflight']['post'];
export type ResaleInput=ResaleOperation['requestBody']['content']['application/json'];
export type ResaleResult=ResaleOperation['responses'][200]['content']['application/json'];
export function validResaleInput(body:ResaleInput){
 return bounded(body.version,1,2147483647)&&validId(body.buyerCountryId)&&validId(body.documentVersionId)&&typeof body.amountCents==='string'&&/^[1-9][0-9]{0,11}$/.test(body.amountCents)&&((validId(body.buyerPartyId)&&body.buyerName===undefined)||(body.buyerPartyId===undefined&&typeof body.buyerName==='string'&&body.buyerName.trim()===body.buyerName&&body.buyerName.length>0&&body.buyerName.length<=200));
}
export async function resalePreflight(id:string,body:ResaleInput){
 if(!validId(id)||!validResaleInput(body))throw Error('Invalid resale preflight');
 const r=await request<ResaleResult>('POST',`/api/v1/staff/shipment-incidents/${id}/resale-preflight`,body);
 if(r.incidentId!==id||r.version!==body.version||r.amountCents!==body.amountCents||r.countryScreenPassed!==true||r.saleEvidenceChecked!==true||r.buyerIdentityVerificationRequired!==true||r.financialExecutionAuthorized!==false||typeof r.knownShareholderBuyer!=='boolean'||r.ownerReviewRequired!==r.knownShareholderBuyer||r.marketPriceReviewRequired!==r.knownShareholderBuyer)throw Error('Invalid resale preflight receipt');
 return r;
}
