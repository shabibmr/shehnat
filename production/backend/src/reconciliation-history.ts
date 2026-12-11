import {createHash} from 'node:crypto';
import type {Pool} from 'pg';
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;
/** Verify original UTF-8 bytes, not JSON reserialization. No release certification. */
export function verifyImportedDiagnostic(reportText:string,sha256:string){
 if(typeof reportText!=='string'||Buffer.byteLength(reportText,'utf8')>8388608||typeof sha256!=='string'||!/^[0-9a-f]{64}$/.test(sha256)||createHash('sha256').update(reportText,'utf8').digest('hex')!==sha256)throw Error('invalid diagnostic digest');
 const report:unknown=JSON.parse(reportText);
 if(!report||typeof report!=='object'||Array.isArray(report)||!('releaseCertified' in report)||report.releaseCertified!==false)throw Error('invalid diagnostic certification');
 return {report,reportText,sha256,provenanceVerified:false,releaseCertified:false};
}
export async function retrieveReconciliationDiagnostic(pool:Pick<Pool,'query'>,actorId:string,id:string){
 if(!uuid.test(actorId)||!uuid.test(id))throw Error('invalid diagnostic identity');
 const {rows}=await pool.query<{result:unknown}>('SELECT public.read_reconciliation_diagnostic($1,$2) result',[actorId,id]);
 const result=rows[0]?.result;
 if(rows.length!==1||!result||typeof result!=='object'||!('id' in result)||result.id!==id||!('reportText' in result)||typeof result.reportText!=='string'||!('sha256' in result)||typeof result.sha256!=='string'||!('releaseCertified' in result)||result.releaseCertified!==false||!('provenanceVerified' in result)||result.provenanceVerified!==false)throw Error('invalid diagnostic response');
 return {id,...verifyImportedDiagnostic(result.reportText,result.sha256)};
}
