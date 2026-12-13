import {captureApiSession,request} from './client';
import {uuid} from './overrun';
import {evidenceMime} from './operationsEvidence';
import type {paths} from './schema';
import {draftKey,isDraftOwner} from '../lib/draftStorage';
type AssigneeGet=paths['/api/v1/shipments/{id}/steps/{stepId}/eligible-assignees']['get'];
type EvidenceGet=paths['/api/v1/shipments/{id}/steps/{stepId}/evidence']['get'];
type EvidencePost=paths['/api/v1/shipments/{id}/steps/{stepId}/evidence']['post'];
type UploadBody=EvidencePost['requestBody']['content']['application/json'];
type UploadReceipt=EvidencePost['responses'][200]['content']['application/json']|EvidencePost['responses'][201]['content']['application/json'];

export type StepScope={shipmentId:string;stepId:string;planRevision:number;executionVersion:number};
export type SavedStepUpload=StepScope&{documentType:string;requestKey:string;filename:string;mimeType:UploadBody['mimeType'];size:number;sha256:string};
type Row=Record<string,unknown>;
const obj=(v:unknown):Row=>{if(!v||typeof v!=='object'||Array.isArray(v))throw Error('Invalid Step response');return v as Row};
const id=(v:unknown):string=>{if(typeof v!=='string'||!uuid(v))throw Error('Invalid Step ID');return v};
const str=(v:unknown,max:number):string=>{if(typeof v!=='string'||!v.trim()||v.length>max)throw Error('Invalid Step response');return v};
const flag=(v:unknown):boolean=>{if(typeof v!=='boolean')throw Error('Invalid Step response');return v};
const rows=(v:unknown,max=100):unknown[]=>{if(!Array.isArray(v)||v.length>max)throw Error('Invalid Step response');return v};
const revision=(v:number)=>Number.isSafeInteger(v)&&v>=0&&v<=2147483647;
function base(s:StepScope){if(!revision(s.planRevision)||!revision(s.executionVersion))throw Error('Invalid Step revision');return '/api/v1/shipments/'+id(s.shipmentId)+'/steps/'+id(s.stepId)}
function query(s:StepScope,after?:string){return '?planRevision='+s.planRevision+'&executionVersion='+s.executionVersion+'&limit=50'+(after?'&after='+id(after):'')}
function check(v:unknown,s:StepScope){const o=obj(v);if(o.shipmentId!==s.shipmentId||o.stepId!==s.stepId||o.planRevision!==s.planRevision||o.executionVersion!==s.executionVersion)throw Error('Step scope changed');return o}
function cursor(items:string[],hasMore:boolean,after?:string){if((hasMore&&items.length!==50)||new Set(items).size!==items.length||items.some((v,i)=>i>0&&v<=items[i-1]!)||(after&&items.some(v=>v<=after)))throw Error('Invalid Step page')}
export function decodeAssignees(v:unknown,s:StepScope,after?:string){
 const o=check(v,s),owner=o.ownerKind;if(owner!=='manager'&&owner!=='operations')throw Error('Invalid Step owner');
 const current=o.currentAssignee===null?null:id(o.currentAssignee),canClear=flag(o.canClear),hasMore=flag(o.hasMore);
 if(canClear!==(current!==null))throw Error('Invalid assignment state');
 const items=rows(o.items,50).map(x=>{const y=obj(x);return {id:id(y.id),displayName:y.displayName===null?null:str(y.displayName,200)}});
 cursor(items.map(x=>x.id),hasMore,after);return {ownerKind:owner,currentAssignee:current,canClear,items,hasMore};
}
export function decodeStepEvidence(v:unknown,s:StepScope,after?:string){
 const o=check(v,s),hasMore=flag(o.hasMore);
 const requirements=rows(o.requirements,30).map(x=>{const y=obj(x);return {documentType:str(y.documentType,100),required:flag(y.required)}});
 if(new Set(requirements.map(x=>x.documentType)).size!==requirements.length)throw Error('Invalid Step requirements');
 const items=rows(o.items,50).map(x=>{const y=obj(x),documentType=str(y.documentType,100),mimeType=str(y.mimeType,100),sizeBytes=str(y.sizeBytes,7),uploadedAt=str(y.uploadedAt,80);
  if(!requirements.some(q=>q.documentType===documentType)||!['application/pdf','image/jpeg','image/png'].includes(mimeType)||!/^([1-9][0-9]{0,6})$/.test(sizeBytes)||Number(sizeBytes)>5242880||!Number.isFinite(Date.parse(uploadedAt)))throw Error('Invalid Step evidence');
  return {documentVersionId:id(y.documentVersionId),documentType,filename:str(y.filename,200),mimeType,sizeBytes,uploadedAt};
 });
 cursor(items.map(x=>x.documentVersionId),hasMore,after);return {requirements,items,hasMore};
}
export async function readStepAssignees(s:StepScope,after?:string){return decodeAssignees(await request<AssigneeGet['responses'][200]['content']['application/json']>('GET',base(s)+'/eligible-assignees'+query(s,after)),s,after)}
export async function readStepEvidence(s:StepScope,after?:string){return decodeStepEvidence(await request<EvidenceGet['responses'][200]['content']['application/json']>('GET',base(s)+'/evidence'+query(s,after)),s,after)}
export function decodeStepReceipt(v:unknown,s:StepScope,kind:string){
 const o=obj(v);if(o.shipmentId!==s.shipmentId||o.stepId!==s.stepId||o.documentType!==kind||o.scanStatus!=='clean')throw Error('Unrecognized Step evidence receipt');
 return {documentVersionId:id(o.documentVersionId),replayed:flag(o.replayed)};
}
// Persist only the scoped intent and fingerprint, never plaintext/base64.
export function decodeSavedStepUpload(v:unknown,s:StepScope):SavedStepUpload{
 const o=check(v,s),filename=str(o.filename,200),sha256=str(o.sha256,64),mimeType=o.mimeType;
 if(typeof o.size!=='number'||!Number.isSafeInteger(o.size)||o.size<1||o.size>5242880||!/^([a-f0-9]{64})$/.test(sha256)||(mimeType!=='application/pdf'&&mimeType!=='image/jpeg'&&mimeType!=='image/png'))throw Error('Invalid saved evidence request');
 return {...s,documentType:str(o.documentType,100),requestKey:id(o.requestKey),filename,mimeType,size:o.size,sha256};
}
export function sameStepUpload(a:SavedStepUpload,b:SavedStepUpload){
 return a.shipmentId===b.shipmentId&&a.stepId===b.stepId&&a.planRevision===b.planRevision&&a.executionVersion===b.executionVersion&&a.documentType===b.documentType&&a.requestKey===b.requestKey&&a.filename===b.filename&&a.mimeType===b.mimeType&&a.size===b.size&&a.sha256===b.sha256;
}
export async function uploadStepEvidence(s:StepScope,kind:string,key:string,file:Pick<File,'name'|'size'|'type'|'arrayBuffer'>,beforeSend?:(intent:SavedStepUpload)=>void){
 const url=base(s)+'/evidence',mimeType=evidenceMime(file),ensure=captureApiSession();
 id(key);str(kind,100);const buffer=await file.arrayBuffer(),bytes=new Uint8Array(buffer);ensure();if(bytes.length!==file.size)throw Error('Evidence file length changed');
 if(beforeSend){
  const digest=await crypto.subtle.digest('SHA-256',buffer);ensure();
  const sha256=Array.from(new Uint8Array(digest),b=>b.toString(16).padStart(2,'0')).join('');
  beforeSend({...s,documentType:kind,requestKey:key,filename:file.name,mimeType,size:bytes.length,sha256});
 }
 ensure();let raw='';for(let i=0;i<bytes.length;i+=8192)raw+=String.fromCharCode(...bytes.subarray(i,i+8192));
 const body:UploadBody={planRevision:s.planRevision,executionVersion:s.executionVersion,documentType:kind,requestKey:key,filename:file.name,mimeType,base64:btoa(raw)};
 const result=decodeStepReceipt(await request<UploadReceipt>('POST',url,body),s,kind);ensure();return result;
}

type HistoricalGet=paths['/api/v1/shipments/{id}/step-evidence-history']['get'];
type HistoricalPost=paths['/api/v1/shipments/{id}/steps/{stepId}/evidence/receipt']['post'];
function historicalFields(v:unknown){
 const o=obj(v),recordedAt=str(o.recordedAt,80);
 if(!Number.isFinite(Date.parse(recordedAt))||typeof o.planRevision!=='number'||!revision(o.planRevision)||typeof o.executionVersion!=='number'||!revision(o.executionVersion)||o.executionVersion<1)throw Error('Invalid historical evidence');
 return {documentVersionId:id(o.documentVersionId),stepId:id(o.stepId),documentType:str(o.documentType,100),planRevision:o.planRevision,executionVersion:o.executionVersion,recordedAt,currentlyClean:flag(o.currentlyClean),linked:flag(o.linked)};
}
export function decodeStepHistory(v:unknown,shipmentId:string,after?:string){
 const o=obj(v);if(o.shipmentId!==id(shipmentId))throw Error('Unexpected shipment evidence history');
 const hasMore=flag(o.hasMore),items=rows(o.items,50).map(x=>({...historicalFields(x),filename:str(obj(x).filename,200)}));
 cursor(items.map(x=>x.documentVersionId),hasMore,after);return {items,hasMore};
}
export async function readStepHistory(shipmentId:string,after?:string){
 const url='/api/v1/shipments/'+id(shipmentId)+'/step-evidence-history?limit=50'+(after?'&after='+id(after):'');
 return decodeStepHistory(await request<HistoricalGet['responses'][200]['content']['application/json']>('GET',url),shipmentId,after);
}
export function decodeHistoricalReceipt(v:unknown,s:SavedStepUpload){
 const o=check(v,s);if(o.requestKey!==s.requestKey||o.documentType!==s.documentType)throw Error('Unrecognized historical receipt');
 return {...historicalFields(o),requestKey:id(o.requestKey)};
}
export async function lookupStepReceipt(saved:SavedStepUpload){
 const s=decodeSavedStepUpload(saved,saved),ensure=captureApiSession();
 const body:HistoricalPost['requestBody']['content']['application/json']={requestKey:s.requestKey,planRevision:s.planRevision,executionVersion:s.executionVersion,documentType:s.documentType,filename:s.filename,mimeType:s.mimeType,sizeBytes:s.size,sha256:s.sha256};
 const result=decodeHistoricalReceipt(await request<HistoricalPost['responses'][200]['content']['application/json']>('POST',base(s)+'/evidence/receipt',body),s);
 ensure();return result;
}
export function savedStepUploads(storage:Parameters<typeof isDraftOwner>[0],owner:string,shipmentId:string){
 if(!isDraftOwner(storage,owner))throw Error('Staff session changed');
 const prefix=draftKey(owner,'step-evidence:'+id(shipmentId)+':'),items:SavedStepUpload[]=[];
 for(let i=0;i<storage.length;i++){
  const key=storage.key(i);if(!key?.startsWith(prefix))continue;
  const [stepId,plan,run,...rest]=key.slice(prefix.length).split(':');
  if(rest.length||!stepId||!plan||!run||!(/^(0|[1-9][0-9]*)$/).test(plan)||!(/^[1-9][0-9]*$/).test(run)||items.length>=100)throw Error('Invalid saved evidence scope');
  const s={shipmentId,stepId,planRevision:Number(plan),executionVersion:Number(run)};base(s);
  const raw=storage.getItem(key);if(raw===null)throw Error('Saved evidence request changed');
  const saved=decodeSavedStepUpload(JSON.parse(raw),s);
  if(items.some(x=>x.requestKey===saved.requestKey))throw Error('Duplicate saved evidence request');
  items.push(saved);
 }
 return items;
}
