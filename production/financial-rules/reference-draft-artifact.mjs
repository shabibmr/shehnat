import {createHash} from 'node:crypto';
import {buildSettlementCandidate} from './settlement-candidate.mjs';
const sha=value=>createHash('sha256').update(JSON.stringify(value)).digest('hex');
/** Build a portable, nonfinancial review artifact. No settlement row, DB grant or command. */
export function createReferenceDraft(diagnostic){
 if(!diagnostic?.snapshot||sha(diagnostic.snapshot)!==diagnostic.inputHash)throw Error('diagnostic hash mismatch');
 const c=buildSettlementCandidate(diagnostic);
 const report={formatVersion:1,kind:'settlement_reference_draft',listingId:c.snapshot.listingId,listingVersionId:c.snapshot.listingVersionId,ruleVersionId:c.snapshot.ruleVersionId,sourceDiagnosticHash:diagnostic.inputHash,sourceSnapshot:diagnostic.snapshot,calculationInputHash:c.inputHash,calculation:c.calculation,policyStatus:'unapproved_reference_only',executionEnabled:false,eligibleForApproval:false,distributionPrepared:false};
 return {report,sha256:sha(report)};
}
export function verifyReferenceDraft(artifact){
 if(!artifact?.report||sha(artifact.report)!==artifact.sha256)throw Error('draft hash mismatch');
 const r=artifact.report;
 if(r.kind!=='settlement_reference_draft'||r.executionEnabled!==false||r.eligibleForApproval!==false||r.distributionPrepared!==false)throw Error('invalid draft status');
 // Recalculate rather than accepting the artifact's amounts. This is integrity, not source authenticity.
 const expected=createReferenceDraft({snapshot:r.sourceSnapshot,inputHash:r.sourceDiagnosticHash,executionEnabled:false,eligibleForApproval:false,blockers:[]});
 if(expected.sha256!==artifact.sha256)throw Error('draft calculation mismatch');
 return expected;
}
