/** Execute a configured local scanner against private copies of pinned inputs.
 * This proves local process execution only, not scanner integrity beyond the
 * configured digest, sandbox isolation, advisory origin, or independent provenance.
 */
import {spawn} from 'node:child_process';
import {createHash} from 'node:crypto';
import {mkdtemp,readFile,writeFile,rm,lstat} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join,isAbsolute} from 'node:path';
const check=(ok,code)=>{if(!ok)throw Error(code)};
const hash=b=>createHash('sha256').update(b).digest('hex');
const hex=v=>typeof v==='string'&&/^[a-f0-9]{64}$/.test(v);
const integer=(v,min,max)=>Number.isSafeInteger(v)&&v>=min&&v<=max;
async function pinned(path,digest,limit){
 check(typeof path==='string'&&isAbsolute(path)&&hex(digest),'SCAN_PIN');
 const stat=await lstat(path);
 check(stat.isFile()&&!stat.isSymbolicLink()&&stat.size<=limit,'SCAN_FILE');
 const bytes=await readFile(path);
 check(bytes.length<=limit&&hash(bytes)===digest,'SCAN_DIGEST');
 return bytes;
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
  return {format:'shehnat-a09-local-scanner-execution-v1',revision,scannerId:policy.scannerId,scannerSha256:policy.scannerSha256,artifactSha256:policy.artifactSha256,advisoryDbSha256:policy.advisoryDbSha256,startedAt,finishedAt:new Date().toISOString(),exitCode:0,stdoutSha256:hash(result.stdout),stderrSha256:hash(result.stderr),report,localProcessExecutionVerified:true,scannerSandboxVerified:false,advisoryOriginVerified:false,independentProvenanceVerified:false,releaseCertified:false};
 }finally{await rm(root,{recursive:true,force:true})}
}
/** Bind actual local output to a previously authenticated OS report.
 * The caller must obtain authenticatedResult from verifyAuthenticatedOsAdvisories.
 * This does not turn a caller-provided object into independent attestation.
 */
export function bindScannerReport(execution,authenticatedResult,report){
 check(execution?.localProcessExecutionVerified===true&&authenticatedResult?.osAdvisorySignatureVerified===true,'SCAN_AUTH');
 for(const k of ['revision','artifactSha256'])check(execution[k]===authenticatedResult[k]&&execution[k]===report[k],'SCAN_BINDING');
 for(const k of ['scannerId','scannerSha256','advisoryDbSha256'])check(execution[k]===report[k],'SCAN_BINDING');
 check(JSON.stringify(execution.report)===JSON.stringify(report),'SCAN_REPORT_BINDING');
 return {...authenticatedResult,localScannerReportMatched:true,scannerExecutionVerified:false,advisoryOriginVerified:false,releaseCertified:false};
}
