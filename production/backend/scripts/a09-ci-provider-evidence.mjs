/** GitHub run identity readback through fixed HTTPS API. No release or artifact attestation claim. */
const check=(ok,code)=>{if(!ok)throw Error(code)};
const id=v=>typeof v==='string'&&/^[1-9][0-9]{0,15}$/.test(v)&&Number.isSafeInteger(Number(v));
const sha=v=>typeof v==='string'&&/^[a-f0-9]{40}$/.test(v);
export async function verifyGithubRunIdentity({repository,runId,runAttempt,sourceRevision,workflowPath,token,timeoutMs=10000}){
 check(typeof repository==='string'&&/^[A-Za-z0-9_.-]+\/[A-Za-z0-9_.-]+$/.test(repository)&&!repository.split('/').some(x=>x==='.'||x==='..'),'PROVIDER_POLICY');
 check(id(runId)&&id(runAttempt)&&sha(sourceRevision)&&typeof workflowPath==='string'&&/^\.github\/workflows\/[A-Za-z0-9_-]+\.ya?ml$/.test(workflowPath),'PROVIDER_POLICY');
 check(typeof token==='string'&&token.length>0&&token.length<=4096&&!/[\s\x00-\x1f]/.test(token)&&Number.isSafeInteger(timeoutMs)&&timeoutMs>=1&&timeoutMs<=30000,'PROVIDER_POLICY');
 const url='https://api.github.com/repos/'+repository+'/actions/runs/'+runId+'/attempts/'+runAttempt;
 let response;
 try{response=await fetch(url,{redirect:'error',signal:AbortSignal.timeout(timeoutMs),headers:{Authorization:'Bearer '+token,Accept:'application/vnd.github+json','X-GitHub-Api-Version':'2022-11-28'}});}catch{throw Error('PROVIDER_UNAVAILABLE');}
 if(response.status!==200||response.url!==url){await response.body?.cancel().catch(()=>{});throw Error('PROVIDER_RESPONSE');}
 const reader=response.body?.getReader();check(reader,'PROVIDER_RESPONSE');
 let total=0;const chunks=[];
 try{for(;;){const {done,value}=await reader.read();if(done)break;total+=value.byteLength;check(total<=262144,'PROVIDER_SIZE');chunks.push(Buffer.from(value));}}
 catch{throw Error('PROVIDER_RESPONSE');}finally{await reader.cancel().catch(()=>{});reader.releaseLock();}
 let run;try{run=JSON.parse(Buffer.concat(chunks).toString('utf8'));}catch{throw Error('PROVIDER_RESPONSE');}
 return {...validateGithubRunResponse(run,{repository,runId,runAttempt,sourceRevision,workflowPath}),providerHttpsReadback:true};
}
// Pure response validation is deliberately not proof that the provider was contacted.
export function validateGithubRunResponse(run,expected){
 check(run&&String(run.id)===expected.runId&&String(run.run_attempt)===expected.runAttempt&&run.head_sha===expected.sourceRevision&&run.path===expected.workflowPath,'PROVIDER_IDENTITY');
 check(run.repository?.full_name===expected.repository&&run.head_repository?.full_name===expected.repository,'PROVIDER_REPOSITORY');
 check(run.status==='completed'&&run.conclusion==='success','PROVIDER_CONCLUSION');
 return {format:'shehnat-a09-provider-run-identity-v1',repository:expected.repository,runId:expected.runId,runAttempt:expected.runAttempt,sourceRevision:expected.sourceRevision,workflowPath:expected.workflowPath,runIdentityMatched:true,artifactAttestationVerified:false,sourceCheckoutVerified:false,builderImageVerified:false,productionReady:false,releaseCertified:false};
}
