import {captureApiSession,request} from './client';
import {evidenceMime} from './operationsEvidence';
import {uuid} from './overrun';
import type {paths} from './schema';
type ExpenseEvidenceGet=paths['/api/v1/shipments/{id}/expense-evidence']['get'];
type ExpenseEvidencePost=paths['/api/v1/shipments/{id}/expense-evidence']['post'];
type UploadBody=ExpenseEvidencePost['requestBody']['content']['application/json'];
type UploadReceipt=ExpenseEvidencePost['responses'][200]['content']['application/json']|ExpenseEvidencePost['responses'][201]['content']['application/json'];
type Row=Record<string,unknown>;
const obj=(v:unknown):Row=>{if(!v||typeof v!=='object'||Array.isArray(v))throw Error('Invalid expense evidence response');return v as Row};
const id=(v:unknown):string=>{if(typeof v!=='string'||!uuid(v))throw Error('Invalid evidence ID');return v};
const text=(v:unknown,max:number):string=>{if(typeof v!=='string'||!v.trim()||v.length>max)throw Error('Invalid evidence metadata');return v};
const flag=(v:unknown):boolean=>{if(typeof v!=='boolean')throw Error('Invalid evidence receipt');return v};
const mime=(v:unknown)=>{if(v!=='application/pdf'&&v!=='image/jpeg'&&v!=='image/png')throw Error('Invalid evidence type');return v};
const base=(shipmentId:string)=>'/api/v1/shipments/'+id(shipmentId)+'/expense-evidence';
export type ExpenseUploadIntent={shipmentId:string;requestKey:string;filename:string;mimeType:ReturnType<typeof mime>;size:number;sha256:string};
export function decodeExpenseUploadIntent(v:unknown,shipmentId:string):ExpenseUploadIntent{
 const o=obj(v),sha256=text(o.sha256,64);
 if(o.shipmentId!==shipmentId||typeof o.size!=='number'||!Number.isSafeInteger(o.size)||o.size<1||o.size>5242880||!/^[a-f0-9]{64}$/.test(sha256))throw Error('Invalid saved expense evidence');
 return {shipmentId:id(shipmentId),requestKey:id(o.requestKey),filename:text(o.filename,200),mimeType:mime(o.mimeType),size:o.size,sha256};
}
export function sameExpenseUpload(a:ExpenseUploadIntent,b:ExpenseUploadIntent){return JSON.stringify(decodeExpenseUploadIntent(a,a.shipmentId))===JSON.stringify(decodeExpenseUploadIntent(b,b.shipmentId))}
export function decodeExpenseEvidence(v:unknown,shipmentId:string,after?:string){
 const o=obj(v),hasMore=flag(o.hasMore);
 if(o.shipmentId!==shipmentId||!Array.isArray(o.items)||o.items.length>50||hasMore&&o.items.length!==50)throw Error('Invalid expense evidence scope');
 const items=o.items.map(value=>{const x=obj(value),sizeBytes=text(x.sizeBytes,7),uploadedAt=text(x.uploadedAt,80);if(!/^[1-9][0-9]{0,6}$/.test(sizeBytes)||Number(sizeBytes)>5242880||!Number.isFinite(Date.parse(uploadedAt)))throw Error('Invalid expense evidence metadata');return {documentVersionId:id(x.documentVersionId),filename:text(x.filename,200),mimeType:mime(x.mimeType),sizeBytes,uploadedAt}});
 const ids=items.map(x=>x.documentVersionId);
 if(new Set(ids).size!==ids.length||ids.some((x,i)=>i>0&&x<=ids[i-1]!)||after&&ids.some(x=>x<=after))throw Error('Invalid expense evidence cursor');
 return {items,hasMore};
}
export async function readExpenseEvidence(shipmentId:string,after?:string){return decodeExpenseEvidence(await request<ExpenseEvidenceGet['responses'][200]['content']['application/json']>('GET',base(shipmentId)+'?limit=50'+(after?'&after='+id(after):'')),shipmentId,after)}
export function decodeExpenseEvidenceReceipt(v:unknown,shipmentId:string){const o=obj(v);if(o.shipmentId!==shipmentId||o.scanStatus!=='clean')throw Error('Invalid expense evidence receipt');return {documentVersionId:id(o.documentVersionId),replayed:flag(o.replayed)}}
export async function uploadExpenseEvidence(shipmentId:string,key:string,file:Pick<File,'name'|'size'|'type'|'arrayBuffer'>,beforeSend:(intent:ExpenseUploadIntent)=>void){
 const url=base(shipmentId),mimeType=evidenceMime(file),ensure=captureApiSession();
 id(key);const buffer=await file.arrayBuffer(),bytes=new Uint8Array(buffer);ensure();if(bytes.length!==file.size)throw Error('Evidence file length changed');
 const digest=await crypto.subtle.digest('SHA-256',buffer);ensure();
 const sha256=Array.from(new Uint8Array(digest),b=>b.toString(16).padStart(2,'0')).join('');
 beforeSend({shipmentId,requestKey:key,filename:file.name,mimeType,size:bytes.length,sha256});ensure();
 let raw='';for(let i=0;i<bytes.length;i+=8192)raw+=String.fromCharCode(...bytes.subarray(i,i+8192));
 const body:UploadBody={requestKey:key,filename:file.name,mimeType,base64:btoa(raw)};
 const result=decodeExpenseEvidenceReceipt(await request<UploadReceipt>('POST',url,body),shipmentId);ensure();return result;
}
