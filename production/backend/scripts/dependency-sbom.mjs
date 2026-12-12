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
if(process.argv[1]&&import.meta.url===pathToFileURL(resolve(process.argv[1])).href){
 try{
  if(process.argv.length!==2)throw Error('unexpected arguments');
  const directory=resolve(dirname(fileURLToPath(import.meta.url)),'..');
  const manifest=JSON.parse(readFileSync(resolve(directory,'package.json'),'utf8'));
  console.log(JSON.stringify(buildDependencyInventory(manifest,readFileSync(resolve(directory,'package-lock.json'))),null,2));
 }catch{console.error('Dependency inventory unavailable or invalid');process.exitCode=1}
}
