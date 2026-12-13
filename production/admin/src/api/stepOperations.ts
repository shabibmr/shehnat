import {captureApiSession,request} from './client';
import {uuid} from './overrun';
import {evidenceMime} from './operationsEvidence';

export type StepScope={shipmentId:string;stepId:string;planRevision:number;executionVersion:number};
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
export async function readStepAssignees(s:StepScope,after?:string){return decodeAssignees(await request<unknown>('GET',base(s)+'/eligible-assignees'+query(s,after)),s,after)}
export async function readStepEvidence(s:StepScope,after?:string){return decodeStepEvidence(await request<unknown>('GET',base(s)+'/evidence'+query(s,after)),s,after)}
export function decodeStepReceipt(v:unknown,s:StepScope,kind:string){
 const o=obj(v);if(o.shipmentId!==s.shipmentId||o.stepId!==s.stepId||o.documentType!==kind||o.scanStatus!=='clean')throw Error('Unrecognized Step evidence receipt');
 return {documentVersionId:id(o.documentVersionId),replayed:flag(o.replayed)};
}
export async function uploadStepEvidence(s:StepScope,kind:string,key:string,file:Pick<File,'name'|'size'|'type'|'arrayBuffer'>){
 const url=base(s)+'/evidence',mimeType=evidenceMime(file),ensure=captureApiSession();
 id(key);str(kind,100);const bytes=new Uint8Array(await file.arrayBuffer());ensure();if(bytes.length!==file.size)throw Error('Evidence file length changed');
 let raw='';for(let i=0;i<bytes.length;i+=8192)raw+=String.fromCharCode(...bytes.subarray(i,i+8192));
 const body={planRevision:s.planRevision,executionVersion:s.executionVersion,documentType:kind,requestKey:key,filename:file.name,mimeType,base64:btoa(raw)};
 const result=decodeStepReceipt(await request<unknown>('POST',url,body),s,kind);ensure();return result;
}
