import {captureApiSession,request} from './client';
import {uuid} from './overrun';
import type {paths} from './schema';

type Body=paths['/api/v1/shipments/{id}/sale-evidence']['post']['requestBody']['content']['application/json'];
export type OperationsEvidenceKind=Extract<Body['documentType'],'amendment_evidence'|'incident_evidence'>;
type EvidenceFile=Pick<File,'name'|'size'|'type'|'arrayBuffer'>;
export function evidenceMime(file:Pick<File,'name'|'size'|'type'>):Body['mimeType'] {
 if(!file.name.trim()||file.name.length>200||!Number.isSafeInteger(file.size)||file.size<1||file.size>5242880)throw Error('Invalid evidence file');
 if(file.type!=='application/pdf'&&file.type!=='image/jpeg'&&file.type!=='image/png')throw Error('Invalid evidence file type');
 return file.type;
}
export function cleanEvidenceVersion(value:unknown):string {
 if(!value||typeof value!=='object'||Array.isArray(value))throw Error('Evidence receipt unavailable');
 const receipt=value as Record<string,unknown>;
 if(receipt.scanStatus!=='clean'||typeof receipt.documentVersionId!=='string'||!uuid(receipt.documentVersionId))throw Error('Evidence receipt is not clean');
 return receipt.documentVersionId;
}
export async function uploadOperationsEvidence(shipmentId:string,kind:OperationsEvidenceKind,file:EvidenceFile):Promise<string>{
 if(!uuid(shipmentId)||(kind!=='amendment_evidence'&&kind!=='incident_evidence'))throw Error('Invalid shipment evidence scope');
 const mimeType=evidenceMime(file),ensureSession=captureApiSession();
 const bytes=new Uint8Array(await file.arrayBuffer());
 ensureSession();
 if(bytes.length!==file.size)throw Error('Evidence file length changed');
 let raw='';for(let i=0;i<bytes.length;i+=8192)raw+=String.fromCharCode(...bytes.subarray(i,i+8192));
 const body:Body={documentType:kind,filename:file.name,mimeType,base64:btoa(raw)};
 ensureSession();
 const receipt=await request<unknown>('POST',`/api/v1/shipments/${shipmentId}/sale-evidence`,body);
 ensureSession();
 return cleanEvidenceVersion(receipt);
}
