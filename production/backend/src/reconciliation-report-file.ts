import {createHash,randomUUID} from 'node:crypto';
import {open,link,unlink} from 'node:fs/promises';
import {join} from 'node:path';
import type {reconcileUnified} from './unified-reconciliation.js';
type Diagnostic=Awaited<ReturnType<typeof reconcileUnified>>;
/** Operator-owned local artifact. Atomic no-overwrite publication; not tamper-proof storage. */
export async function persistReconciliationReport(directory:string,diagnostic:Diagnostic){
 const bytes=JSON.stringify(diagnostic.report);
 const digest=createHash('sha256').update(bytes).digest('hex');
 if(digest!==diagnostic.sha256||diagnostic.report.releaseCertified!==false)throw Error('invalid diagnostic hash or certification');
 const final=join(directory,'reconciliation-'+digest+'.json');
 const temp=join(directory,'.reconciliation-'+randomUUID()+'.tmp');
 const handle=await open(temp,'wx',0o600);
 try{
  try{await handle.writeFile(JSON.stringify(diagnostic)+'\n');await handle.sync()}finally{await handle.close()}
  // Hard link is atomic and refuses replacement of an existing report.
  await link(temp,final);
 }finally{await unlink(temp)}
 return {path:final,sha256:digest};
}
