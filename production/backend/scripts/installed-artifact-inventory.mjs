#!/usr/bin/env node
import {createHash} from 'node:crypto';
import {lstatSync,readdirSync,readFileSync,readlinkSync,realpathSync} from 'node:fs';
import {resolve,join,relative,sep,isAbsolute} from 'node:path';
import {pathToFileURL} from 'node:url';
import {spawnSync} from 'node:child_process';
import {inspectLockfile} from './dependency-preflight.mjs';
const hash=bytes=>createHash('sha256').update(bytes).digest('hex');
const name=/^(?:@[A-Za-z0-9_.-]+\/)?[A-Za-z0-9_.-]+$/;
const sort=(a,b)=>a<b?-1:a>b?1:0;
function regular(path){const s=lstatSync(path);if(!s.isFile()||s.isSymbolicLink())throw Error('unsafe package file');return readFileSync(path)}
function directory(path){const s=lstatSync(path);if(!s.isDirectory()||s.isSymbolicLink())throw Error('unsafe installation directory')}
function exists(path){try{lstatSync(path);return true}catch(e){if(e.code==='ENOENT')return false;throw e}}
/** Hash extracted package bytes, not the registry archive. Never follow symlinks. */
function contentDigest(root){
 const digest=createHash('sha256');let fileCount=0,byteCount=0;
 function walk(dir){
  directory(dir);
  for(const child of readdirSync(dir).sort(sort)){
   if(dir===root&&child==='node_modules')continue;
   const p=join(dir,child),s=lstatSync(p),key=relative(root,p).split(sep).join('/');
   if(s.isSymbolicLink())throw Error('symlink in installed package');
   if(s.isDirectory())walk(p);
   else if(s.isFile()){
    const bytes=regular(p);fileCount++;byteCount+=bytes.length;
    digest.update(JSON.stringify([key,s.mode&0o111,bytes.length,hash(bytes)])+'\n');
   }else throw Error('unsupported installed package entry');
  }
 }
 walk(root);
 return {fileCount,byteCount,contentSha256:digest.digest('hex')};
}
/** Inspect actual packages, including unexpected installations, against npm v3 lock paths. */
export function inspectInstalledArtifacts(root,manifest,lockBytes,{runtimeOnly=false}={}){
 const lock=JSON.parse(lockBytes.toString('utf8'));
 if(inspectLockfile(manifest,lock).errors.length)throw Error('invalid lockfile');
 const packages=lock.packages,found=new Set(),components=[],executables=[];
 function walkModules(dir,scope){
  directory(dir);
  for(const entry of readdirSync(dir).sort(sort)){
   if(entry==='.package-lock.json'){regular(join(dir,entry));continue}
   if(entry==='.bin'){
    const bin=join(dir,entry);directory(bin);
    for(const child of readdirSync(bin).sort(sort)){
     const link=join(bin,child);const st=lstatSync(link);
     if(!/^[A-Za-z0-9_.-]+$/.test(child)||!st.isSymbolicLink())throw Error('unsafe npm executable');
     const target=readlinkSync(link);if(isAbsolute(target))throw Error('absolute npm executable target');
     const targetPath=realpathSync(link),rel=relative(realpathSync(dir),targetPath).split(sep).join('/');
     if(!rel||rel==='..'||rel.startsWith('../')||isAbsolute(rel)||rel.startsWith('.bin/'))throw Error('npm executable outside installation');
     const bytes=regular(targetPath);executables.push({path:(scope?scope+'/':'')+'node_modules/.bin/'+child,target:rel,contentSha256:hash(bytes)});
    }
    continue;
   }
   if(entry.startsWith('@')){
    if(!/^@[A-Za-z0-9_.-]+$/.test(entry)||entry==='@.'||entry==='@..')throw Error('invalid package scope');
    const scopeDir=join(dir,entry);directory(scopeDir);
    for(const child of readdirSync(scopeDir).sort(sort))walkPackage(scopeDir,child,entry+'/'+child,scope);
   }else walkPackage(dir,entry,entry,scope);
  }
 }
 function walkPackage(dir,child,pkgName,scope){
  if(!name.test(pkgName)||pkgName.split('/').some(x=>x==='.'||x==='..'))throw Error('invalid installed package name');
  const path=(scope?scope+'/':'')+'node_modules/'+pkgName;
  const p=join(dir,child);directory(p);
  const expected=packages[path];if(!expected||found.has(path)||runtimeOnly&&expected.dev===true)throw Error('unexpected installed package');
  const actual=JSON.parse(regular(join(p,'package.json')).toString('utf8'));
  if(actual.name!==pkgName||actual.version!==expected.version)throw Error('installed package identity mismatch');
  found.add(path);components.push({path,name:pkgName,version:actual.version,...contentDigest(p)});
  const nested=join(p,'node_modules');if(exists(nested))walkModules(nested,path);
 }
 walkModules(join(root,'node_modules'),'');
 const omitted=[];
 for(const [path,p] of Object.entries(packages)){
  if(path===''||found.has(path))continue;
  if(p.optional!==true&&!(runtimeOnly&&p.dev===true))throw Error('required installed package missing');
  omitted.push(path);
 }
 components.sort((a,b)=>sort(a.path,b.path));
 return {format:'shehnat-installed-npm-inventory',formatVersion:1,mode:runtimeOnly?'runtime':'full',lockSha256:hash(lockBytes),componentCount:components.length,components,executables:executables.sort((a,b)=>sort(a.path,b.path)),omitted:omitted.sort(sort),archiveIntegrityVerified:false,provenanceVerified:false,releaseCertified:false};
}
export function parseDpkgInventory(output){
 const records=[],seen=new Set();
 for(const line of output.trimEnd().split('\n')){
  const parts=line.split('\t');
  if(parts.length!==4)throw Error('invalid OS package inventory');
  const [name,version,architecture,status]=parts;
  if(status!=='installed')continue;
  if(!/^[a-z0-9][a-z0-9+.-]*(?::[a-z0-9-]+)?$/.test(name)||!version||!/^[A-Za-z0-9.+:~_-]+$/.test(version)||!/^[a-z0-9-]+$/.test(architecture))throw Error('invalid installed OS package');
  const key=name+'\t'+architecture;if(seen.has(key))throw Error('duplicate OS package');seen.add(key);records.push({name,version,architecture});
 }
 if(!records.length)throw Error('empty OS package inventory');
 records.sort((a,b)=>sort(a.name+'\t'+a.architecture,b.name+'\t'+b.architecture));
 return {format:'shehnat-dpkg-installed-inventory',formatVersion:1,componentCount:records.length,components:records,securityScanVerified:false,releaseCertified:false};
}
function readOs(){
 const r=spawnSync('dpkg-query',['-W','-f=${binary:Package}\\t${Version}\\t${Architecture}\\t${db:Status-Status}\\n'],{encoding:'utf8',timeout:15000,maxBuffer:8*1024*1024,env:{PATH:'/usr/bin:/bin',LANG:'C',LC_ALL:'C'}});
 if(r.error||r.status!==0)throw Error('OS inventory unavailable');
 return parseDpkgInventory(r.stdout);
}
if(process.argv[1]&&import.meta.url===pathToFileURL(resolve(process.argv[1])).href){
 try{
  const [root,...flags]=process.argv.slice(2);
  if(!root||flags.some(x=>!['--runtime','--dpkg'].includes(x))||new Set(flags).size!==flags.length)throw Error('invalid inventory arguments');
  directory(root);
  const manifest=JSON.parse(regular(join(root,'package.json')).toString('utf8')),lock=regular(join(root,'package-lock.json'));
  const npm=inspectInstalledArtifacts(root,manifest,lock,{runtimeOnly:flags.includes('--runtime')});
  console.log(JSON.stringify({npm,...(flags.includes('--dpkg')?{os:readOs()}:{})},null,2));
 }catch{console.error('Installed artifact evidence unavailable or invalid');process.exitCode=1}
}
