import {test} from 'node:test';import assert from 'node:assert/strict';
import {mkdtempSync,mkdirSync,writeFileSync,rmSync,symlinkSync} from 'node:fs';
import {tmpdir} from 'node:os';import {join} from 'node:path';
import {inspectInstalledArtifacts,parseDpkgInventory} from '../scripts/installed-artifact-inventory.mjs';
const manifest={name:'fixture',version:'1.0.0',dependencies:{alpha:'1.0.0'},devDependencies:{beta:'1.0.0'}};
const pkg=(name,dev=false)=>({version:'1.0.0',resolved:'https://registry.npmjs.org/'+name+'/-/'+name+'-1.0.0.tgz',integrity:'sha512-'+Buffer.alloc(64).toString('base64'),...(dev?{dev:true}:{})});
const lock=Buffer.from(JSON.stringify({name:manifest.name,version:manifest.version,lockfileVersion:3,requires:true,packages:{'':manifest,'node_modules/alpha':pkg('alpha'),'node_modules/beta':pkg('beta',true)}}));
function fixture(t){
 const root=mkdtempSync(join(tmpdir(),'artifact-inventory-'));t.after(()=>rmSync(root,{recursive:true,force:true}));
 const add=name=>{const p=join(root,'node_modules',name);mkdirSync(p,{recursive:true});writeFileSync(join(p,'package.json'),JSON.stringify({name,version:'1.0.0'}));writeFileSync(join(p,'index.js'),'export {};');return p};
 add('alpha');add('beta');return {root,add};
}
test('actual content changes alter extracted artifact digest, without claiming archive attestation',t=>{
 const {root}=fixture(t),read=()=>inspectInstalledArtifacts(root,manifest,lock);
 const first=read();assert.deepEqual(first,read());assert.equal(first.componentCount,2);assert.equal(first.provenanceVerified,false);
 writeFileSync(join(root,'node_modules/alpha/index.js'),'export const changed=true;');
 assert.notEqual(first.components[0].contentSha256,read().components[0].contentSha256);
});
test('missing required package, unknown package and symlink fail closed; runtime can omit development',t=>{
 const {root,add}=fixture(t);
 rmSync(join(root,'node_modules/beta'),{recursive:true});
 assert.throws(()=>inspectInstalledArtifacts(root,manifest,lock),/required installed package missing/);
 assert.equal(inspectInstalledArtifacts(root,manifest,lock,{runtimeOnly:true}).componentCount,1);
 const unexpected=add('untracked');assert.throws(()=>inspectInstalledArtifacts(root,manifest,lock,{runtimeOnly:true}),/unexpected/);rmSync(unexpected,{recursive:true});
 symlinkSync(join(root,'node_modules/alpha/index.js'),join(root,'node_modules/alpha/link.js'));
 assert.throws(()=>inspectInstalledArtifacts(root,manifest,lock,{runtimeOnly:true}),/symlink/);
});
test('dpkg inventory includes installed versions and architecture and rejects malformed or duplicate entries',()=>{
 const line='libc6:amd64\t2.36-9+deb12u7\tamd64\tinstalled';
 const result=parseDpkgInventory(line+'\nold\t1.0\tall\tconfig-files\n');
 assert.deepEqual(result.components,[{name:'libc6:amd64',version:'2.36-9+deb12u7',architecture:'amd64'}]);assert.equal(result.securityScanVerified,false);
 assert.throws(()=>parseDpkgInventory(line+'\n'+line),/duplicate/);assert.throws(()=>parseDpkgInventory('invalid'),/invalid/);
});

test('npm executable inventory rejects links outside installed modules',t=>{
 const {root}=fixture(t),bin=join(root,'node_modules/.bin');mkdirSync(bin);
 symlinkSync('../alpha/index.js',join(bin,'alpha'));
 const first=inspectInstalledArtifacts(root,manifest,lock);assert.equal(first.executables[0].target,'alpha/index.js');
 writeFileSync(join(root,'outside.js'),'unsafe');symlinkSync('../../outside.js',join(bin,'outside'));
 assert.throws(()=>inspectInstalledArtifacts(root,manifest,lock),/outside installation/);
});
