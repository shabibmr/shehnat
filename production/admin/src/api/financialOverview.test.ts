import {expect,it} from 'vitest';
import {decodeTreasury,decodeFinancial,validRange} from './financialOverview';
const asOf='2026-12-12T00:00:00Z';
it('preserves exact signed cents and distinguishes gross flows from balances',()=>{
 const t={asOf,treasuryBalanceCents:'-9007199254740993',proposedRequestCents:'20',approvedRequestCents:'30',grossExecutedContributionCents:'9007199254740994',fundingStatuses:{executed:'10'}};
 expect(decodeTreasury(t).treasuryBalanceCents).toBe('-9007199254740993');expect(()=>decodeTreasury({...t,treasuryBalanceCents:1})).toThrow();
 const f={asOf,accountBalancesCents:{treasury:'1',reserve:'0'},withdrawalStatuses:{},reconciliationStatus:'not_certified'};
 expect(decodeFinancial(f).accountBalancesCents.reserve).toBe('0');expect(()=>decodeFinancial({...f,reconciliationStatus:'certified'})).toThrow();
});
it('accepts only real bounded exclusive UTC ranges',()=>{expect(validRange('2026-01-01','2026-12-31')).toBe(true);expect(validRange('2026-02-30','2026-03-01')).toBe(false);expect(validRange('2026-01-01','2026-01-01')).toBe(false);expect(validRange('2025-01-01','2026-12-01')).toBe(false);});
