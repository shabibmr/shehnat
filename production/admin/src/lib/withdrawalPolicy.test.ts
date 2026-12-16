import {describe,expect,it} from 'vitest';
import {withdrawalActions,withdrawalFingerprint,assertWithdrawalReceipt} from './withdrawalPolicy';
const row={id:'withdrawal',party_id:'party',amount_cents:'999999',bank_name_snapshot:'Bank',bank_last_four_snapshot:'1234',status:'pending',version:1,hold_status:'held',finance_approved_by:null,owner_approved_by:null,created_at:'date'};
describe('withdrawal decision evidence',()=>{
 it('requires independent owner approval at the exact threshold',()=>{
  const high={...row,amount_cents:'1000000',status:'review',version:2,finance_approved_by:'finance'};
  expect(withdrawalActions(high,'finance')).toEqual(['reject']);
  expect(withdrawalActions(high,'owner')).toEqual(['owner_approve','reject']);
  expect(withdrawalActions({...high,amount_cents:'999999'},'owner')).toEqual([]);
 });
 it('blocks invalid hold, amount and version evidence',()=>{
  expect(withdrawalActions({...row,hold_status:'released'},'finance')).toEqual([]);
  expect(withdrawalActions({...row,amount_cents:'1000000001'},'finance')).toEqual([]);
  expect(withdrawalActions({...row,version:0},'finance')).toEqual([]);
  expect(withdrawalActions({...row,status:'rejected'},'finance')).toEqual([]);
 });
 it('binds confirmation to bank, amount, checker and version changes',()=>{
  for(const changed of [{...row,bank_last_four_snapshot:'4321'},{...row,amount_cents:'1000000'},{...row,finance_approved_by:'finance'},{...row,version:2}])expect(withdrawalFingerprint(changed)).not.toBe(withdrawalFingerprint(row));
 });
 it('verifies exact threshold, version, identity and returned state',()=>{
  expect(()=>assertWithdrawalReceipt(row,'finance_approve',{id:row.id,version:2,status:'approved'})).not.toThrow();
  const high={...row,amount_cents:'1000000'};
  expect(()=>assertWithdrawalReceipt(high,'finance_approve',{id:row.id,version:2,status:'review'})).not.toThrow();
  expect(()=>assertWithdrawalReceipt(high,'finance_approve',{id:row.id,version:2,status:'approved'})).toThrow();
  expect(()=>assertWithdrawalReceipt(row,'reject',{id:'other',version:2,status:'rejected'})).toThrow();
  expect(()=>assertWithdrawalReceipt(row,'reject',{id:row.id,version:1,status:'rejected'})).toThrow();
 });
});
