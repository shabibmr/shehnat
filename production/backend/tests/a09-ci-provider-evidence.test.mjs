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
