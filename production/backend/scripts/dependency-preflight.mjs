#!/usr/bin/env node
import {readFileSync,readdirSync,lstatSync} from 'node:fs';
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
  // Every lock path consists of npm installation levels; reject phantom directory trees.
  if(!/^(?:node_modules\/(?:@[A-Za-z0-9_.-]+\/)?[A-Za-z0-9_.-]+\/)*node_modules\/(?:@[A-Za-z0-9_.-]+\/)?[A-Za-z0-9_.-]+$/.test(path)||path.split('/').some(x=>x==='.'||x==='..'||x==='@.'||x==='@..')||!object(p)){errors.push('invalid package entry');continue}
  const nesting=path.lastIndexOf('/node_modules/');
  if(nesting>=0&&!Object.hasOwn(lock.packages,path.slice(0,nesting)))errors.push(path+': missing parent installation');
  if(p.link===true||typeof p.version!=='string'||!/^[0-9]+\.[0-9]+\.[0-9]+(?:[-+][A-Za-z0-9.+-]+)?$/.test(p.version))errors.push(path+': non-registry version');
  let url;
  try{url=new URL(p.resolved)}catch{}
  if(!url||url.origin!=='https://registry.npmjs.org'||url.username||url.password||url.search||url.hash||!url.pathname.endsWith('.tgz'))errors.push(path+': unapproved tarball origin');
  // Bind a registry URL to the exact installed package name and version, not just its host.
  // Alias/workspace packages are intentionally unsupported by this repository-specific policy.
  const installedName=path.split('node_modules/').at(-1),basename=installedName.split('/').at(-1);
  if(p.name!==undefined&&p.name!==installedName)errors.push(path+': unsupported package alias');
  if(p.resolved!=='https://registry.npmjs.org/'+installedName+'/-/'+basename+'-'+p.version+'.tgz')errors.push(path+': tarball identity mismatch');
  if(typeof p.integrity!=='string'||!/^sha512-[A-Za-z0-9+/]{86}==$/.test(p.integrity)||Buffer.from(p.integrity.slice(7),'base64').length!==64||Buffer.from(p.integrity.slice(7),'base64').toString('base64')!==p.integrity.slice(7))errors.push(path+': missing SHA-512 integrity');
  if(p.hasInstallScript===true)installScripts.push({path,version:p.version});
 }
 return {errors,packageCount,installScripts};
}
export function inspectContainerBases(source){
 const bases=[];
 // Unsupported continuation/directive syntax must not silently evade base inventory.
 if(/^\s*#\s*escape\s*=/im.test(source)||/^\s*(FROM|COPY|ADD|RUN)\b[^\r\n]*\\\s*$/im.test(source))return [{image:'unsupported Dockerfile syntax',pinned:false}];
 // Conservative scanner: heredocs and a custom frontend can hide build instructions.
 if(/^\s*#\s*syntax\s*=/im.test(source)||/^\s*(RUN|COPY|ADD)\b[^\r\n]*<</im.test(source))return [{image:'unsupported Dockerfile frontend or heredoc',pinned:false}];
 const stages=new Set();let stageCount=0;
 for(const line of source.split(/\r?\n/)){
  if(/^\s*(COPY|ADD)\s/i.test(line)){
   const flags=line.trim().split(/\s+/).slice(1);
   // Remote ADD inputs (including git and URL sources) require separate approved content verification.
   if(/^\s*ADD\s/i.test(line)&&/(?:https?:\/\/|git:\/\/|ssh:\/\/|git@|github\.com[:/])/i.test(line))bases.push({image:'unverified remote ADD source',pinned:false});
   const from=flags.find(x=>x.startsWith('--from='));
   if(from){const image=from.slice(7);const internal=stages.has(image.toLowerCase())||(/^(0|[1-9][0-9]*)$/.test(image)&&Number(image)<stageCount-1);
    if(!internal)bases.push({image,pinned:/^[A-Za-z0-9_./:-]+@sha256:[0-9a-f]{64}$/.test(image)})}
   else if(flags.includes('--from')||/--from\s*=/.test(line))bases.push({image:'unsupported COPY source',pinned:false});
   continue;
  }
  if(/^\s*RUN\s+(?:(?:--[a-z-]+(?:=[^\s]+)?\s+)*?)--mount(?:=|\s)/i.test(line)){bases.push({image:'unresolved RUN mount source',pinned:false});continue}
  if(!/^\s*FROM\s/i.test(line))continue;
  stageCount++;
  const parts=line.trim().split(/\s+/);let i=1;
  if(parts[i]?.startsWith('--platform='))i++;
  const image=parts[i];const rest=parts.slice(i+1);
  const alias=rest.length===2&&rest[0].toLowerCase()==='as'&&/^[A-Za-z0-9_-]+$/.test(rest[1])?rest[1].toLowerCase():null;
  const validTail=rest.length===0||alias!==null;
  const pinned=Boolean(validTail&&image&&(image==='scratch'||stages.has(image.toLowerCase())||/^[A-Za-z0-9_./:-]+@sha256:[0-9a-f]{64}$/.test(image)));
  bases.push({image:image??'unrecognized',pinned});
  if(alias&&pinned)stages.add(alias);
 }
 if(!bases.length)throw Error('missing container base');
 return bases;
}
/** Conservative source scanner for the repository's block-style YAML uses entries.
 * Not a general YAML parser; unsupported/indirect references are unresolved.
 */
export function inspectActionReferences(source){
 const references=[];
 for(const [index,line] of source.split(/\r?\n/).entries()){
  const m=line.match(/^\s*(?:-\s*)?uses:\s*(.*?)\s*$/);
  if(!m){if(/(?:^|[,{]\s*)['\"]?uses['\"]?\s*:/.test(line.trim())&&!line.trim().startsWith('#'))references.push({line:index+1,reference:'unresolved',local:false,pinned:false});continue}
  const ref=m[1].replace(/\s+#.*$/,'').replace(/^(['"])(.*)\1$/,'$2');
  const local=/^\.\/[A-Za-z0-9_./-]+$/.test(ref)&&!ref.split('/').includes('..');
  const pinned=/^[A-Za-z0-9_.-]+\/[A-Za-z0-9_.-]+(?:\/[A-Za-z0-9_./-]+)?@[0-9a-f]{40}$/.test(ref);
  references.push({line:index+1,reference:/^[A-Za-z0-9_./:@-]{1,300}$/.test(ref)?ref:'unresolved',local,pinned});
 }
 return references;
}
export function inspectRepositoryActions(root){
 const paths=[];
 for(const dir of ['.github','.github/workflows','.github/actions'])if(!lstatSync(resolve(root,dir)).isDirectory())throw Error('unsafe workflow directory');
 for(const entry of readdirSync(resolve(root,'.github/workflows'),{withFileTypes:true}).sort((a,b)=>a.name.localeCompare(b.name))){if(!/\.ya?ml$/.test(entry.name))continue;if(!entry.isFile()||entry.isSymbolicLink())throw Error('unsafe workflow source');paths.push('.github/workflows/'+entry.name);}
 for(const entry of readdirSync(resolve(root,'.github/actions'),{withFileTypes:true})){
  if(entry.isSymbolicLink())throw Error('unsafe local action directory');
  if(!entry.isDirectory())continue;
  for(const file of readdirSync(resolve(root,'.github/actions',entry.name),{withFileTypes:true}))if(/^action\.ya?ml$/.test(file.name)){if(!file.isFile()||file.isSymbolicLink())throw Error('unsafe local action source');paths.push('.github/actions/'+entry.name+'/'+file.name);}
 }
 const inventory=new Set(paths);
 return paths.sort().map(path=>({path,references:inspectActionReferences(readFileSync(resolve(root,path),'utf8')).map(ref=>{if(!ref.local)return ref;const dir=ref.reference.slice(2).replace(/\/$/,'');const resolved=inventory.has(dir+'/action.yml')||inventory.has(dir+'/action.yaml')||inventory.has(dir);return {...ref,local:resolved}})}));
}
export function inspectAuditResult(document,exitCode){
 if(!object(document)||document.error||document.auditReportVersion!==2||!object(document.metadata)||!object(document.metadata.vulnerabilities)||!object(document.vulnerabilities)||![0,1].includes(exitCode))throw Error('audit unavailable or malformed');
 const counts=document.metadata.vulnerabilities,keys=['info','low','moderate','high','critical','total'];
 if(keys.some(k=>!Number.isSafeInteger(counts[k])||counts[k]<0)||keys.slice(0,-1).reduce((n,k)=>n+counts[k],0)!==counts.total||Object.keys(document.vulnerabilities).length!==counts.total)throw Error('inconsistent audit counts');
 const actual=Object.fromEntries(keys.slice(0,-1).map(k=>[k,0]));
 for(const v of Object.values(document.vulnerabilities)){
  if(!object(v)||typeof v.severity!=='string'||!Object.hasOwn(actual,v.severity))throw Error('invalid advisory severity');
  actual[v.severity]++;
 }
 if(keys.slice(0,-1).some(k=>actual[k]!==counts[k]))throw Error('inconsistent advisory severity counts');
 if(exitCode===0&&counts.total!==0||exitCode===1&&counts.total===0)throw Error('audit exit mismatch');
 // Preserve actionable registry evidence without logging arbitrary advisory text or raw output.
 const safeName=value=>typeof value==='string'&&/^(?:@[a-zA-Z0-9_.-]+\/)?[a-zA-Z0-9_.-]+$/.test(value);
 const safeRange=value=>typeof value==='string'&&value.length<=200&&/^[a-zA-Z0-9.*+<>=~^| -]+$/.test(value)?value:null;
 const packages=Object.entries(document.vulnerabilities).sort(([a],[b])=>a.localeCompare(b)).map(([name,v])=>{
  if(!safeName(name))throw Error('invalid advisory package identity');
  const via=Array.isArray(v.via)?v.via.map(item=>{
   if(typeof item==='string')return safeName(item)?{dependency:item}:null;
   if(!object(item))return null;
   const url=typeof item.url==='string'&&/^https:\/\/github\.com\/advisories\/GHSA-[a-z0-9-]+$/i.test(item.url)?item.url:null;
   return {source:Number.isSafeInteger(item.source)?item.source:null,advisoryUrl:url,range:safeRange(item.range)};
  }).filter(Boolean):[];
  const fix=v.fixAvailable===true?{available:true}:object(v.fixAvailable)&&safeName(v.fixAvailable.name)&&typeof v.fixAvailable.version==='string'&&/^[0-9]+\.[0-9]+\.[0-9]+(?:[-+][A-Za-z0-9.+-]+)?$/.test(v.fixAvailable.version)?{available:true,name:v.fixAvailable.name,version:v.fixAvailable.version,isSemVerMajor:v.fixAvailable.isSemVerMajor===true}:{available:false};
  return {name,severity:v.severity,range:safeRange(v.range),via,fix};
 });
 return {counts:Object.fromEntries(keys.map(k=>[k,counts[k]])),packages,passed:counts.total===0};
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
 const containerBases=['production/backend/Dockerfile','production/backend/Dockerfile.staging','production/staging/Admin.Dockerfile'].map(path=>({path,bases:inspectContainerBases(readFileSync(resolve(root,path),'utf8'))}));
 const unpinned=containerBases.some(x=>x.bases.some(b=>!b.pinned));
 const actionReferences=inspectRepositoryActions(root);
 const unpinnedActions=actionReferences.flatMap(f=>f.references.filter(r=>!r.local&&!r.pinned).map(r=>({path:f.path,...r})));
 const advisories=audit?auditBackend(directory):null;
 // Advisory check and verified digest selection are independent release prerequisites.
 return {lockSha256:sha(lockBytes),...integrity,containerBases,actionReferences,unpinnedActions,audit:advisories,releaseCertified:false,passed:integrity.errors.length===0&&(!requirePinned||(!unpinned&&unpinnedActions.length===0))&&(!audit||advisories?.passed===true)};
}
if(process.argv[1]&&import.meta.url===pathToFileURL(resolve(process.argv[1])).href){
 const args=process.argv.slice(2);
 if(args.some(a=>!['--audit','--require-pinned'].includes(a))){console.error('Usage: node dependency-preflight.mjs [--audit] [--require-pinned]');process.exitCode=2}
 else try{const result=preflight({audit:args.includes('--audit'),requirePinned:args.includes('--require-pinned')});console.log(JSON.stringify(result,null,2));if(!result.passed)process.exitCode=1}catch{console.error('Dependency preflight unavailable or invalid');process.exitCode=1}
}
