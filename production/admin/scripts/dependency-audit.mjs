// Point-in-time registry advisory check for the locked Admin runtime and build
// graph. Reuse the backend's tested strict, sanitized audit-result parser.
// Do not install, run lifecycle scripts, auto-fix, or modify the lockfile.
import {createHash} from 'node:crypto';
import {readFileSync} from 'node:fs';
import {dirname,resolve} from 'node:path';
import {fileURLToPath} from 'node:url';
import {spawnSync} from 'node:child_process';
import {inspectAuditResult} from '../../backend/scripts/dependency-preflight.mjs';

const directory=resolve(dirname(fileURLToPath(import.meta.url)),'..');
const lock=resolve(directory,'package-lock.json');
const digest=()=>createHash('sha256').update(readFileSync(lock)).digest('hex');
function runAudit(omitDev){
 const r=spawnSync('npm',['audit',...(omitDev?['--omit=dev']:['--include=dev']),
  '--json','--audit-level=info','--registry=https://registry.npmjs.org'],{
  cwd:directory,encoding:'utf8',timeout:120000,maxBuffer:16*1024*1024,
  env:{...process.env,NPM_CONFIG_IGNORE_SCRIPTS:'true'}
 });
 if(r.error||r.signal)throw Error('Admin npm audit unavailable');
 return inspectAuditResult(JSON.parse(r.stdout),r.status);
}
try{
 const lockSha256=digest(),runtime=runAudit(true),full=runAudit(false);
 if(digest()!==lockSha256)throw Error('Admin lockfile changed during audit');
 const passed=runtime.passed&&full.passed;
 console.log(JSON.stringify({lockSha256,runtime,full,passed,releaseCertified:false},null,2));
 if(!passed)process.exitCode=1;
}catch{
 console.error('Admin dependency advisory evidence unavailable or malformed');process.exitCode=1;
}
