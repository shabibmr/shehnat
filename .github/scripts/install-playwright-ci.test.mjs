import test from 'node:test';
import assert from 'node:assert/strict';
import {mkdtempSync,mkdirSync,writeFileSync,readFileSync,existsSync,symlinkSync,rmSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {spawnSync} from 'node:child_process';

const feed='https://packages.microsoft.com/ubuntu/24.04/prod';
const source=readFileSync(new URL('./install-playwright-ci.sh',import.meta.url),'utf8');
function fixture(t,{list=`deb ${feed} noble main\n`,deb822=null,link=false,exit=0,runner='github-hosted',failRestore=false}={}){
 const root=mkdtempSync(join(tmpdir(),'playwright-apt-test-'));
 t.after(()=>rmSync(root,{recursive:true,force:true}));
 const feeds=join(root,'feeds'),bin=join(root,'bin'),local=join(root,'node_modules','.bin'),runnerTemp=join(root,'runner-temp');
 for(const dir of [feeds,bin,local,runnerTemp])mkdirSync(dir,{recursive:true});
 const listPath=join(feeds,'microsoft-prod.list'),sourcesPath=join(feeds,'microsoft-prod.sources');
 if(link){writeFileSync(join(root,'target.list'),list);symlinkSync(join(root,'target.list'),listPath)}else if(list!==null)writeFileSync(listPath,list);
 if(deb822!==null)writeFileSync(sourcesPath,deb822);
 const script=join(root,'installer.sh');
 // Replace only the two production fixture paths in the copied script. No real apt or sudo is used.
 writeFileSync(script,source.replaceAll('/etc/apt/sources.list.d/',feeds+'/'));
 writeFileSync(join(bin,'sudo'),`#!/bin/bash\nif [[ "$FAIL_RESTORE" == true && "$*" == *playwright-apt.* && "\${@: -1}" == *feeds/microsoft-prod.list ]]; then exit 1; fi\nexec "$@"\n`,{mode:0o755});
 writeFileSync(join(local,'playwright'),`#!/bin/bash\nprintf '%s\\n' "$*" > "$FIXTURE/args"\nfor name in microsoft-prod.list microsoft-prod.sources; do [[ -e "$FIXTURE/feeds/$name" ]] && echo "$name" >> "$FIXTURE/visible"; done\nexit "$INSTALL_EXIT"\n`,{mode:0o755});
 const result=spawnSync('bash',[script],{cwd:root,encoding:'utf8',env:{...process.env,PATH:bin+':'+process.env.PATH,FIXTURE:root,GITHUB_ACTIONS:'true',RUNNER_ENVIRONMENT:runner,RUNNER_OS:'Linux',RUNNER_TEMP:runnerTemp,INSTALL_EXIT:String(exit),FAIL_RESTORE:String(failRestore)}});
 return {result,listPath,sourcesPath,list,deb822,visible:existsSync(join(root,'visible'))?readFileSync(join(root,'visible'),'utf8'):'',args:existsSync(join(root,'args'))?readFileSync(join(root,'args'),'utf8').trim():null};
}
test('exact feed is temporarily isolated, restored, and project-local install is mandatory',t=>{
 const x=fixture(t);assert.equal(x.result.status,0,x.result.stderr);assert.equal(x.visible,'');assert.equal(readFileSync(x.listPath,'utf8'),x.list);assert.equal(x.args,'install --with-deps chromium');
});
test('installer failure propagates after restoration',t=>{
 const x=fixture(t,{exit:100});assert.equal(x.result.status,100);assert.equal(readFileSync(x.listPath,'utf8'),x.list);
});
test('mixed and prefix-lookalike HTTP feeds are not moved',t=>{
 const x=fixture(t,{list:`deb ${feed} noble main\ndeb ${feed}-other noble main\n`});assert.equal(x.result.status,0);assert.match(x.visible,/microsoft-prod.list/);
});
test('mixed non-HTTP source is not moved',t=>{
 const x=fixture(t,{list:`deb ${feed} noble main\ndeb file:/local noble main\n`});assert.equal(x.result.status,0);assert.match(x.visible,/microsoft-prod.list/);
});
test('deb822 and trailing slash are restored',t=>{
 const x=fixture(t,{list:null,deb822:`Types: deb\nURIs: ${feed}/\nSuites: noble\nComponents: main\n`});assert.equal(x.result.status,0,x.result.stderr);assert.equal(x.visible,'');assert.equal(readFileSync(x.sourcesPath,'utf8'),x.deb822);
});
test('symlink is not moved',t=>{
 const x=fixture(t,{link:true});assert.equal(x.result.status,0);assert.match(x.visible,/microsoft-prod.list/);
});
test('self-hosted runner fails closed before installation',t=>{
 const x=fixture(t,{runner:'self-hosted'});assert.equal(x.result.status,1);assert.equal(x.args,null);assert.equal(readFileSync(x.listPath,'utf8'),x.list);
});
test('one restore failure does not prevent restoring the other source',t=>{
 const x=fixture(t,{deb822:`Types: deb\nURIs: ${feed}\nSuites: noble\nComponents: main\n`,failRestore:true});assert.equal(x.result.status,1);assert.equal(existsSync(x.listPath),false);assert.equal(readFileSync(x.sourcesPath,'utf8'),x.deb822);assert.match(x.result.stderr,/Failed to restore/);
});
