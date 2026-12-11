#!/usr/bin/env node
import {readFileSync} from 'node:fs';
import {createHash} from 'node:crypto';
import {isDeepStrictEqual} from 'node:util';
import {spawnSync} from 'node:child_process';
import {fileURLToPath,pathToFileURL} from 'node:url';
import {dirname,resolve} from 'node:path';

const sha=bytes=>createHash('sha256').update(bytes).digest('hex');
function object(v){return v!==null&&typeof v==='object'&&!Array.isArray(v)}
export function inspectLockfile(manifest,lock){
 const errors=[],installScripts=[];
 if(!object(manifest)||!object(lock)||lock.lockfileVersion!==3||lock.requires!==true||!object(lock.packages)||!object(lock.packages['']))return {errors:['invalid v3 lockfile'],packageCount:0,installScripts};
 const root=lock.packages[''];
 for(const key of ['name','version','dependencies','devDependencies','optionalDependencies','peerDependencies','engines']){
  if(!isDeepStrictEqual(manifest[key],root[key]))errors.push('root mismatch: '+key);
 }
 if(lock.name!==manifest.name||lock.version!==manifest.version)errors.push('lock identity mismatch');
 let packageCount=0;
 for(const [path,p] of Object.entries(lock.packages)){
  if(path==='')continue;
  packageCount++;
  if(!/^node_modules\/(?:[A-Za-z0-9@_.-]+\/)*[A-Za-z0-9@_.-]+$/.test(path)||path.split('/').some(x=>x==='.'||x==='..')||!object(p)){errors.push('invalid package entry');continue}
  if(p.link===true||typeof p.version!=='string'||!/^[0-9]+\.[0-9]+\.[0-9]+(?:[-+][A-Za-z0-9.+-]+)?$/.test(p.version))errors.push(path+': non-registry version');
  let url;
  try{url=new URL(p.resolved)}catch{}
  if(!url||url.origin!=='https://registry.npmjs.org'||url.username||url.password||url.search||url.hash||!url.pathname.endsWith('.tgz'))errors.push(path+': unapproved tarball origin');
  if(typeof p.integrity!=='string'||!/^sha512-[A-Za-z0-9+/]{86}==$/.test(p.integrity)||Buffer.from(p.integrity.slice(7),'base64').length!==64)errors.push(path+': missing SHA-512 integrity');
  if(p.hasInstallScript===true)installScripts.push({path,version:p.version});
 }
 return {errors,packageCount,installScripts};
}
export function inspectContainerBases(source){
 const bases=[];
 for(const line of source.split(/\r?\n/)){
  if(!/^\s*FROM\s/i.test(line))continue;
  const image=line.trim().split(/\s+/)[1];
  if(!image||image.startsWith('--')||!/@sha256:[0-9a-f]{64}$/.test(image))bases.push({image:image??'unrecognized',pinned:false});
  else bases.push({image,pinned:true});
 }
 if(!bases.length)throw Error('missing container base');
 return bases;
}
export function inspectAuditResult(document,exitCode){
 if(!object(document)||document.error||document.auditReportVersion!==2||!object(document.metadata)||!object(document.metadata.vulnerabilities)||!object(document.vulnerabilities)||![0,1].includes(exitCode))throw Error('audit unavailable or malformed');
 const counts=document.metadata.vulnerabilities,keys=['info','low','moderate','high','critical','total'];
 if(keys.some(k=>!Number.isSafeInteger(counts[k])||counts[k]<0)||keys.slice(0,-1).reduce((n,k)=>n+counts[k],0)!==counts.total||Object.keys(document.vulnerabilities).length!==counts.total)throw Error('inconsistent audit counts');
 if(exitCode===0&&counts.total!==0||exitCode===1&&counts.total===0)throw Error('audit exit mismatch');
 return {counts:Object.fromEntries(keys.map(k=>[k,counts[k]])),passed:counts.total===0};
}
/** Optional explicit operator audit. Does not install, modify dependencies or run tests.
 * The report is a point-in-time advisory lookup, not proof of supply-chain safety.
 */
function auditBackend(directory){
 const result=spawnSync('npm',['audit','--omit=dev','--json','--audit-level=info','--registry=https://registry.npmjs.org'],{cwd:directory,encoding:'utf8',timeout:120000,maxBuffer:16*1024*1024,env:{...process.env,NPM_CONFIG_IGNORE_SCRIPTS:'true'}});
 if(result.error||result.signal)throw Error('npm audit could not complete');
 return inspectAuditResult(JSON.parse(result.stdout),result.status);
}
export function preflight({root=resolve(dirname(fileURLToPath(import.meta.url)),'../../..'),audit=false,requirePinned=false}={}){
 const directory=resolve(root,'production/backend');
 const manifest=JSON.parse(readFileSync(resolve(directory,'package.json'),'utf8'));
 const lockBytes=readFileSync(resolve(directory,'package-lock.json'));
 const integrity=inspectLockfile(manifest,JSON.parse(lockBytes.toString('utf8')));
 const containerBases=['Dockerfile','Dockerfile.staging'].map(path=>({path,bases:inspectContainerBases(readFileSync(resolve(directory,path),'utf8'))}));
 const unpinned=containerBases.some(x=>x.bases.some(b=>!b.pinned));
 const advisories=audit?auditBackend(directory):null;
 // Advisory check and verified digest selection are independent release prerequisites.
 return {lockSha256:sha(lockBytes),...integrity,containerBases,audit:advisories,releaseCertified:false,passed:integrity.errors.length===0&&(!requirePinned||!unpinned)&&(!audit||advisories?.passed===true)};
}
if(process.argv[1]&&import.meta.url===pathToFileURL(resolve(process.argv[1])).href){
 const args=process.argv.slice(2);
 if(args.some(a=>!['--audit','--require-pinned'].includes(a))){console.error('Usage: node dependency-preflight.mjs [--audit] [--require-pinned]');process.exitCode=2}
 else try{const result=preflight({audit:args.includes('--audit'),requirePinned:args.includes('--require-pinned')});console.log(JSON.stringify(result,null,2));if(!result.passed)process.exitCode=1}catch{console.error('Dependency preflight unavailable or invalid');process.exitCode=1}
}
