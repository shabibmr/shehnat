/** Execute a configured local scanner against private copies of pinned inputs.
 * This proves local process execution only, not scanner integrity beyond the
 * configured digest, sandbox isolation, advisory origin, or independent provenance.
 */
import {spawn} from 'node:child_process';
import {createHash} from 'node:crypto';
import {mkdtemp,open,writeFile,rm} from 'node:fs/promises';
import {constants} from 'node:fs';
import {createConfiguredEvidenceAuthenticator} from './a09-authenticated-evidence.mjs';
import {verifyAuthenticatedOsAdvisories} from './a09-os-advisory-evidence.mjs';
const executions=new WeakMap();
const freezeJson=v=>{if(v&&typeof v==='object'){for(const x of Object.values(v))freezeJson(x);Object.freeze(v)}return v};
import {tmpdir} from 'node:os';
import {join,isAbsolute} from 'node:path';
const check=(ok,code)=>{if(!ok)throw Error(code)};
const hash=b=>createHash('sha256').update(b).digest('hex');
const hex=v=>typeof v==='string'&&/^[a-f0-9]{64}$/.test(v);
const integer=(v,min,max)=>Number.isSafeInteger(v)&&v>=min&&v<=max;
async function pinned(path,digest,limit){
 check(typeof path==='string'&&isAbsolute(path)&&hex(digest),'SCAN_PIN');
 check(Number.isInteger(constants.O_NOFOLLOW)&&Number.isInteger(constants.O_NONBLOCK),'SCAN_PLATFORM');
 let fd;
 try{fd=await open(path,constants.O_RDONLY|constants.O_NOFOLLOW|constants.O_NONBLOCK)}catch{throw Error('SCAN_FILE')}
 try{
  const before=await fd.stat({bigint:true});
  check(before.isFile()&&before.size<=BigInt(limit),'SCAN_FILE');
  const bytes=Buffer.alloc(Number(before.size));
  let offset=0;
  while(offset<bytes.length){
   const {bytesRead}=await fd.read(bytes,offset,Math.min(65536,bytes.length-offset),offset);
   check(bytesRead>0,'SCAN_FILE_CHANGED');offset+=bytesRead;
  }
  const extra=await fd.read(Buffer.alloc(1),0,1,offset);
  const after=await fd.stat({bigint:true});
  check(extra.bytesRead===0&&before.size===after.size&&before.mtimeNs===after.mtimeNs&&before.ctimeNs===after.ctimeNs,'SCAN_FILE_CHANGED');
  check(hash(bytes)===digest,'SCAN_DIGEST');return bytes;
 }finally{await fd.close()}
}
function execute(file,args,cwd,timeout,maxOutput){
 return new Promise((resolve,reject)=>{
  const child=spawn(file,args,{cwd,env:{PATH:'/usr/bin:/bin',HOME:cwd,TMPDIR:cwd,LANG:'C',LC_ALL:'C',TZ:'UTC'},shell:false,detached:true,stdio:['ignore','pipe','pipe']});
  let failure=null,total=0;const stdout=[],stderr=[];
  const kill=code=>{if(!failure)failure=code;try{process.kill(-child.pid,'SIGKILL')}catch{child.kill('SIGKILL')}};
  const timer=setTimeout(()=>kill('SCAN_TIMEOUT'),timeout);
  for(const [stream,buffer] of [[child.stdout,stdout],[child.stderr,stderr]])stream.on('data',chunk=>{
   total+=chunk.length;if(total>maxOutput){kill('SCAN_OUTPUT_LIMIT');return}if(!failure)buffer.push(chunk);
  });
  child.once('error',()=>{failure='SCAN_SPAWN'});
  // Kill surviving members even if the group leader exits successfully.
  child.once('exit',()=>{if(child.pid)try{process.kill(-child.pid,'SIGKILL');failure??='SCAN_DESCENDANTS'}catch(e){if(e.code!=='ESRCH')failure??='SCAN_CLEANUP'}});
  child.once('close',(code,signal)=>{clearTimeout(timer);if(failure||code!==0||signal)reject(Error(failure??'SCAN_EXIT'));else resolve({stdout:Buffer.concat(stdout),stderr:Buffer.concat(stderr)})});
 });
}
export async function executePinnedScanner({policy,artifactPath,advisoryDbPath,revision}){
 check(process.platform!=='win32','SCAN_PLATFORM');
 check(policy&&typeof policy.scannerId==='string'&&/^[A-Za-z0-9_.-]{1,80}$/.test(policy.scannerId)&&/^[a-f0-9]{40}$/.test(revision),'SCAN_POLICY');
 check(integer(policy.timeoutMs,50,120000)&&integer(policy.maxOutputBytes,128,8*1024*1024),'SCAN_LIMIT');
 const scanner=await pinned(policy.executable,policy.scannerSha256,64*1024*1024);
 const artifact=await pinned(artifactPath,policy.artifactSha256,256*1024*1024);
 const db=await pinned(advisoryDbPath,policy.advisoryDbSha256,256*1024*1024);
 const root=await mkdtemp(join(tmpdir(),'a09-scan-'));
 try{
  const exe=join(root,'scanner'),input=join(root,'artifact'),database=join(root,'advisory-db');
  await writeFile(exe,scanner,{mode:0o500,flag:'wx'});
  await writeFile(input,artifact,{mode:0o400,flag:'wx'});
  await writeFile(database,db,{mode:0o400,flag:'wx'});
  const startedAt=new Date().toISOString();
  // Fixed adapter protocol: scanner receives only local input paths, no caller args.
  const result=await execute(exe,['--artifact',input,'--advisory-db',database,'--format','json'],root,policy.timeoutMs,policy.maxOutputBytes);
  let report;try{report=JSON.parse(result.stdout.toString('utf8'))}catch{throw Error('SCAN_JSON')}
  check(report&&typeof report==='object'&&!Array.isArray(report),'SCAN_JSON');
  for(const [path,expected] of [[exe,policy.scannerSha256],[input,policy.artifactSha256],[database,policy.advisoryDbSha256]])await pinned(path,expected,256*1024*1024);
  const evidence=freezeJson({format:'shehnat-a09-local-scanner-execution-v1',revision,scannerId:policy.scannerId,scannerSha256:policy.scannerSha256,artifactSha256:policy.artifactSha256,advisoryDbSha256:policy.advisoryDbSha256,startedAt,finishedAt:new Date().toISOString(),exitCode:0,stdoutSha256:hash(result.stdout),stderrSha256:hash(result.stderr),report,localProcessExecutionVerified:true,scannerSandboxVerified:false,advisoryOriginVerified:false,independentProvenanceVerified:false,releaseCertified:false});
  executions.set(evidence,evidence.report);return evidence;
 }finally{await rm(root,{recursive:true,force:true})}
}
/** Authenticate the exact local report using externally configured scanner trust.
 * No claim of independent provider verification or complete OS coverage.
 */
export function bindScannerReport(execution,{envelope,scannerPolicy,nowMs}={}){
 check(executions.has(execution),'SCAN_AUTH');
 const report=executions.get(execution);
 check(scannerPolicy&&Number.isSafeInteger(nowMs)&&nowMs>=0,'SCAN_AUTH');
 for(const k of ['revision','artifactSha256','scannerId','scannerSha256','advisoryDbSha256'])check(execution[k]===report[k],'SCAN_BINDING');
 for(const k of ['scannerId','scannerSha256','advisoryDbSha256'])check(execution[k]===scannerPolicy[k],'SCAN_BINDING');
 check(report.format==='shehnat-os-advisories-v1','SCAN_REPORT_FORMAT');
 const signer=createConfiguredEvidenceAuthenticator(scannerPolicy)({kind:'os-advisory',record:report,envelope,keyFingerprint:scannerPolicy.keyFingerprint,nowMs});
 return {format:'shehnat-a09-authenticated-local-scanner-report-v1',revision:execution.revision,artifactSha256:execution.artifactSha256,scannerId:execution.scannerId,scannerSha256:execution.scannerSha256,advisoryDbSha256:execution.advisoryDbSha256,signer,localScannerReportMatched:true,localProcessExecutionVerified:true,osAdvisorySignatureVerified:true,reportedOsCoverageVerified:false,scannerExecutionVerified:false,advisoryOriginVerified:false,independentProvenanceVerified:false,releaseCertified:false};
}

/** Verify complete signed OS coverage against the genuine local execution.
 * The installed inventory remains a separately supplied observation; this
 * does not establish artifact extraction, sandbox or advisory origin trust.
 */
export function verifyExecutedOsAdvisories(execution,{supplyChain,envelope,scannerPolicy,nowMs,maxAgeMs}={}){
 const local=bindScannerReport(execution,{envelope,scannerPolicy,nowMs});
 const report=executions.get(execution);
 const result=verifyAuthenticatedOsAdvisories({supplyChain,report,envelope,scannerPolicy,nowMs,maxAgeMs});
 check(result.revision===local.revision&&result.artifactSha256===local.artifactSha256,'SCAN_BINDING');
 check(result.osAdvisorySigner.payloadSha256===local.signer.payloadSha256&&result.osAdvisorySigner.spkiSha256===local.signer.spkiSha256,'SCAN_AUTH');
 return {...result,format:'shehnat-a09-executed-os-advisories-v1',localScannerReportMatched:true,localProcessExecutionVerified:true,localScannerStdoutSha256:execution.stdoutSha256,scannerSandboxVerified:false,scannerExecutionVerified:false,advisoryOriginVerified:false,independentProvenanceVerified:false,releaseCertified:false};
}
