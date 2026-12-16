#!/usr/bin/env node
import {readFileSync} from 'node:fs';
import {createHash} from 'node:crypto';
import {dirname,resolve} from 'node:path';
import {fileURLToPath,pathToFileURL} from 'node:url';
import {inspectLockfile} from './dependency-preflight.mjs';

const hash=bytes=>createHash('sha256').update(bytes).digest('hex');
/** Deterministic lockfile inventory, not an installed-image or signed SBOM. */
export function buildDependencyInventory(manifest,lockBytes){
 const lock=JSON.parse(lockBytes.toString('utf8'));
 const inspection=inspectLockfile(manifest,lock);
 if(inspection.errors.length)throw Error('invalid dependency lockfile');
 const components=Object.entries(lock.packages).filter(([path])=>path!=='').sort(([a],[b])=>a<b?-1:a>b?1:0).map(([path,p])=>{
  const name=path.split('node_modules/').at(-1);
  const purl='pkg:npm/'+name.split('/').map(encodeURIComponent).join('/')+'@'+encodeURIComponent(p.version);
  return {path,name,version:p.version,purl,sha512:Buffer.from(p.integrity.slice(7),'base64').toString('hex'),developmentOnly:p.dev===true,optional:p.optional===true,hasInstallScript:p.hasInstallScript===true};
 });
 return {format:'shehnat-lockfile-component-inventory',formatVersion:1,package:{name:manifest.name,version:manifest.version},lockSha256:hash(lockBytes),componentCount:components.length,components,installedArtifactsVerified:false,releaseCertified:false};
}
/** CycloneDX 1.5 lockfile projection, not a runtime/OS or attested artifact inventory. */
export function buildCycloneDx(manifest,lockBytes){
 const inventory=buildDependencyInventory(manifest,lockBytes);
 const packages=JSON.parse(lockBytes.toString('utf8')).packages;
 const rootRef='lock:root';
 const ref=path=>path===''?rootRef:'lock:'+path;
 const parent=path=>path.slice(0,Math.max(0,path.lastIndexOf('/node_modules/')));
 function locate(path,name,peer=false){
  if(!/^(?:@[a-zA-Z0-9_.-]+\/)?[a-zA-Z0-9_.-]+$/.test(name))throw Error('invalid dependency name');
  let scope=peer?parent(path):path;
  for(;;){
   const candidate=(scope?scope+'/':'')+'node_modules/'+name;
   if(Object.hasOwn(packages,candidate))return candidate;
   if(!scope)return null;
   scope=parent(scope);
  }
 }
 const dependencies=[],missingOptional=[];
 for(const path of Object.keys(packages).sort()){
  const entry=packages[path],targets=new Set();
  const direct={...entry.dependencies,...entry.optionalDependencies,...(path===''?entry.devDependencies:{})};
  for(const name of Object.keys(direct).sort()){
   const found=locate(path,name);
   if(found!==null)targets.add(ref(found));
   else if(Object.hasOwn(entry.optionalDependencies??{},name))missingOptional.push(path+':'+name);
   else throw Error('unresolved required dependency');
  }
  for(const name of Object.keys(entry.peerDependencies??{}).sort()){
   const found=locate(path,name,true);
   if(found!==null)targets.add(ref(found));
   else if(entry.peerDependenciesMeta?.[name]?.optional===true)missingOptional.push(path+':'+name);
   else throw Error('unresolved required peer dependency');
  }
  dependencies.push({ref:ref(path),dependsOn:[...targets].sort()});
 }
 const properties=[
  {name:'shehnat:source',value:'npm-lockfile-v3'},
  {name:'shehnat:lockSha256',value:inventory.lockSha256},
  {name:'shehnat:installedArtifactsVerified',value:'false'},
  {name:'shehnat:releaseCertified',value:'false'},
  ...[...new Set(missingOptional)].sort().map(value=>({name:'shehnat:unresolvedOptionalDependency',value}))
 ];
 return {bomFormat:'CycloneDX',specVersion:'1.5',version:1,
  metadata:{component:{type:'application','bom-ref':rootRef,name:manifest.name,...(typeof manifest.version==='string'?{version:manifest.version}:{})},properties},
  components:inventory.components.map(component=>({type:'library','bom-ref':ref(component.path),name:component.name,version:component.version,purl:component.purl,
   properties:[{name:'shehnat:npmTarballSha512',value:component.sha512},{name:'shehnat:lockPath',value:component.path},{name:'shehnat:developmentOnly',value:String(component.developmentOnly)},{name:'shehnat:optional',value:String(component.optional)},{name:'shehnat:hasInstallScript',value:String(component.hasInstallScript)}]})),
  dependencies};
}
if(process.argv[1]&&import.meta.url===pathToFileURL(resolve(process.argv[1])).href){
 try{
  const args=process.argv.slice(2);if(args.length>1||(args.length===1&&args[0]!=='--cyclonedx'))throw Error('unexpected arguments');
  const directory=resolve(dirname(fileURLToPath(import.meta.url)),'..');
  const manifest=JSON.parse(readFileSync(resolve(directory,'package.json'),'utf8'));
  const bytes=readFileSync(resolve(directory,'package-lock.json'));console.log(JSON.stringify(args[0]==='--cyclonedx'?buildCycloneDx(manifest,bytes):buildDependencyInventory(manifest,bytes),null,2));
 }catch{console.error('Dependency inventory unavailable or invalid');process.exitCode=1}
}
