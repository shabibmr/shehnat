import {test} from 'node:test';
import assert from 'node:assert/strict';
import {validateGithubRunResponse,verifyGithubRunIdentity} from '../scripts/a09-ci-provider-evidence.mjs';
const expected={repository:'example/repo',runId:'123',runAttempt:'2',sourceRevision:'a'.repeat(40),workflowPath:'.github/workflows/build.yml'};
const run={id:123,run_attempt:2,head_sha:expected.sourceRevision,path:expected.workflowPath,repository:{full_name:expected.repository},head_repository:{full_name:expected.repository},status:'completed',conclusion:'success'};
test('a09 provider response binds run attempt and source without claiming artifact proof',()=>{
 const e=validateGithubRunResponse(run,expected);assert.equal(e.runIdentityMatched,true);assert.equal(e.artifactAttestationVerified,false);assert.equal(e.releaseCertified,false);
});
test('a09 provider response rejects substituted run attempt and workflow',()=>{
 for(const changes of [{id:124},{run_attempt:1},{head_sha:'b'.repeat(40)},{path:'.github/workflows/other.yml'}])assert.throws(()=>validateGithubRunResponse({...run,...changes},expected),/PROVIDER_IDENTITY/);
});
test('a09 provider response rejects fork and unsuccessful run',()=>{
 assert.throws(()=>validateGithubRunResponse({...run,head_repository:{full_name:'fork/repo'}},expected),/PROVIDER_REPOSITORY/);
 for(const changes of [{status:'in_progress'},{conclusion:'failure'},{conclusion:'cancelled'}])assert.throws(()=>validateGithubRunResponse({...run,...changes},expected),/PROVIDER_CONCLUSION/);
});
test('a09 provider request rejects invalid repository and token before network access',async()=>{
 await assert.rejects(verifyGithubRunIdentity({...expected,repository:'../repo',token:'synthetic'}),/PROVIDER_POLICY/);
 await assert.rejects(verifyGithubRunIdentity({...expected,token:'bad token'}),/PROVIDER_POLICY/);
});

test('a09 provider HTTP boundary sends fixed authenticated attempt request',async t=>{
 let calls=0;
 t.mock.method(globalThis,'fetch',async (url,opts)=>{
  calls++;assert.equal(url,'https://api.github.com/repos/example/repo/actions/runs/123/attempts/2');
  assert.equal(opts.redirect,'error');assert.equal(opts.headers.Authorization,'Bearer synthetic');
  assert.ok(opts.signal instanceof AbortSignal);
  const response=new Response(JSON.stringify(run));Object.defineProperty(response,'url',{value:url});return response;
 });
 const e=await verifyGithubRunIdentity({...expected,token:'synthetic'});
 assert.equal(calls,1);assert.equal(e.providerHttpsReadback,true);assert.equal(e.releaseCertified,false);
});
test('a09 provider HTTP boundary rejects non-success and substituted response URL',async t=>{
 const mock=t.mock.method(globalThis,'fetch',async url=>{const r=new Response('{}',{status:403});Object.defineProperty(r,'url',{value:url});return r;});
 await assert.rejects(verifyGithubRunIdentity({...expected,token:'synthetic'}),/PROVIDER_RESPONSE/);
 mock.mock.mockImplementation(async()=>{const r=new Response(JSON.stringify(run));Object.defineProperty(r,'url',{value:'https://example.invalid/'});return r;});
 await assert.rejects(verifyGithubRunIdentity({...expected,token:'synthetic'}),/PROVIDER_RESPONSE/);
});
test('a09 provider HTTP boundary rejects oversized and malformed JSON and sanitizes transport errors',async t=>{
 const mock=t.mock.method(globalThis,'fetch',async url=>{const r=new Response('x'.repeat(262145));Object.defineProperty(r,'url',{value:url});return r;});
 await assert.rejects(verifyGithubRunIdentity({...expected,token:'synthetic'}),/PROVIDER_RESPONSE/);
 mock.mock.mockImplementation(async url=>{const r=new Response('{');Object.defineProperty(r,'url',{value:url});return r;});
 await assert.rejects(verifyGithubRunIdentity({...expected,token:'synthetic'}),/PROVIDER_RESPONSE/);
 mock.mock.mockImplementation(async()=>{throw Error('private credential');});
 await assert.rejects(verifyGithubRunIdentity({...expected,token:'synthetic'}),e=>e.message==='PROVIDER_UNAVAILABLE');
});
