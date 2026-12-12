import {createHash} from 'node:crypto';
import type {Pool} from 'pg';
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;
/** Verify original UTF-8 bytes, not JSON reserialization. No release certification. */
export function verifyImportedDiagnostic(reportText:string,sha256:string){
 if(typeof reportText!=='string'||Buffer.byteLength(reportText,'utf8')>8388608||Buffer.from(reportText,'utf8').toString('utf8')!==reportText||typeof sha256!=='string'||!/^[0-9a-f]{64}$/.test(sha256)||createHash('sha256').update(reportText,'utf8').digest('hex')!==sha256)throw Error('invalid diagnostic digest');
 const report:unknown=JSON.parse(reportText);
 if(!report||typeof report!=='object'||Array.isArray(report)||!('releaseCertified' in report)||report.releaseCertified!==false)throw Error('invalid diagnostic certification');
 return {report,reportText,sha256,provenanceVerified:false,releaseCertified:false};
}
export async function retrieveReconciliationDiagnostic(pool:Pick<Pool,'query'>,actorId:string,id:string){
 if(typeof actorId!=='string'||typeof id!=='string'||!uuid.test(actorId)||!uuid.test(id))throw Error('invalid diagnostic identity');
 const {rows}=await pool.query<{result:unknown}>('SELECT public.read_reconciliation_diagnostic($1,$2) result',[actorId,id]);
 const result=rows[0]?.result;
 if(rows.length!==1||!result||typeof result!=='object'||!('id' in result)||result.id!==id||!('reportText' in result)||typeof result.reportText!=='string'||!('sha256' in result)||typeof result.sha256!=='string'||!('releaseCertified' in result)||result.releaseCertified!==false||!('provenanceVerified' in result)||result.provenanceVerified!==false)throw Error('invalid diagnostic response');
 return {id,...verifyImportedDiagnostic(result.reportText,result.sha256)};
}

type DiagnosticMetadata={id:string;importedAt:string;sha256:string;byteCount:number;releaseCertified:false};
/** Operator-only metadata page; cursor is exclusive and must advance in descending UUID order. */
export async function listReconciliationDiagnostics(pool:Pick<Pool,'query'>,actorId:string,before:string|null=null,limit=25){
 if(typeof actorId!=='string'||!uuid.test(actorId)||(before!==null&&(typeof before!=='string'||!uuid.test(before)))||!Number.isInteger(limit)||limit<1||limit>50)throw Error('invalid diagnostic page');
 const {rows}=await pool.query<{result:unknown}>('SELECT public.list_reconciliation_diagnostics($1,$2,$3) result',[actorId,before,limit]);
 const result=rows[0]?.result;
 if(rows.length!==1||!result||typeof result!=='object'||Array.isArray(result)||!('items' in result)||!Array.isArray(result.items)||result.items.length>limit||!('nextBefore' in result)||!('provenanceVerified' in result)||result.provenanceVerified!==false)throw Error('invalid diagnostic page response');
 const items:DiagnosticMetadata[]=[];let previous=before;
 for(const raw of result.items as unknown[]){
  if(!raw||typeof raw!=='object'||Array.isArray(raw)||!('id' in raw)||typeof raw.id!=='string'||!uuid.test(raw.id)||(previous!==null&&raw.id>=previous)||!('importedAt' in raw)||typeof raw.importedAt!=='string'||!Number.isFinite(Date.parse(raw.importedAt))||!('sha256' in raw)||typeof raw.sha256!=='string'||!/^[0-9a-f]{64}$/.test(raw.sha256)||!('byteCount' in raw)||typeof raw.byteCount!=='number'||!Number.isInteger(raw.byteCount)||raw.byteCount<2||raw.byteCount>8388608||!('releaseCertified' in raw)||raw.releaseCertified!==false)throw Error('invalid diagnostic metadata');
  items.push({id:raw.id,importedAt:raw.importedAt,sha256:raw.sha256,byteCount:raw.byteCount,releaseCertified:false});previous=raw.id;
 }
 const nextBefore=result.nextBefore;
 if(nextBefore!==null&&(typeof nextBefore!=='string'||items.length!==limit||nextBefore!==items.at(-1)?.id))throw Error('invalid diagnostic page cursor');
 return {items,nextBefore,provenanceVerified:false as const};
}
