import {expect,it} from 'vitest';
import {decodeSettlementDiagnostics} from './settlementDiagnostics';
const listing='01900000-0000-7000-8000-000000000001',v='01900000-0000-7000-8000-000000000002',id='01900000-0000-7000-8000-000000000003',rule='01900000-0000-7000-8000-000000000004';
const evidence={listingId:listing,listingVersionId:v,listingVersion:3,listingStatus:'live',financialRuleVersionId:rule,ruleStatus:'approved',capitalCents:'9007199254740993',refundCents:'1',receiptCents:'0',expenseCents:'0',escrowCents:null,executionEnabled:false,eligibleForApproval:false,coverage:'aggregate_diagnostic_only'};
const row={id,revision:2,listingVersionId:v,evidenceHash:'a'.repeat(64),capturedAt:'2026-12-13T00:00:00Z',reviewDisposition:'examined',evidence};
const response={items:[row],nextBefore:null,executionEnabled:false,eligibleForApproval:false};
it('preserves exact cents, immutable revision and nonfinancial disposition',()=>{
 const r=decodeSettlementDiagnostics(response,listing,null).items[0]!;
 expect(r.capitalCents).toBe('9007199254740993');expect(r.escrowCents).toBeNull();expect(r.reviewDisposition).toBe('examined');
});
it('rejects authority flags, mismatched listing or revision identity and malformed amounts',()=>{
 expect(()=>decodeSettlementDiagnostics({...response,eligibleForApproval:true},listing,null)).toThrow();
 for(const e of [{...evidence,executionEnabled:true},{...evidence,listingId:v},{...evidence,listingVersionId:rule},{...evidence,capitalCents:12}])expect(()=>decodeSettlementDiagnostics({...response,items:[{...row,evidence:e}]},listing,null)).toThrow();
});
it('rejects duplicate, stale or fabricated pagination and unknown dispositions',()=>{
 expect(()=>decodeSettlementDiagnostics({...response,items:[row,{...row,revision:1}]},listing,null)).toThrow();
 expect(()=>decodeSettlementDiagnostics(response,listing,2)).toThrow();
 expect(()=>decodeSettlementDiagnostics({...response,nextBefore:2},listing,null)).toThrow();
 expect(()=>decodeSettlementDiagnostics({...response,items:[{...row,reviewDisposition:'approved'}]},listing,null)).toThrow();
});
