import {describe,expect,it} from 'vitest';
import {capitalCommand,type CapitalForm} from './equityCapital';
const form:CapitalForm={kind:'contribution',direction:'increase',amount:'12,500.50',date:'2026-12-01',reason:' Wire received '};
const today='2026-12-16';
describe('capital command',()=>{
 it('keeps exact cents and trims the reason',()=>{
  expect(capitalCommand(form,today)).toEqual({command:{kind:'contribution',amountCents:'1250050',effectiveDate:'2026-12-01',reason:'Wire received'}});
 });
 it('signs withdrawals and decreasing adjustments negative',()=>{
  expect(capitalCommand({...form,kind:'withdrawal'},today)).toMatchObject({command:{amountCents:'-1250050'}});
  expect(capitalCommand({...form,kind:'adjustment',direction:'decrease'},today)).toMatchObject({command:{amountCents:'-1250050'}});
  expect(capitalCommand({...form,kind:'adjustment',direction:'increase'},today)).toMatchObject({command:{amountCents:'1250050'}});
  expect(capitalCommand({...form,kind:'opening_balance',direction:'decrease'},today)).toMatchObject({command:{amountCents:'1250050'}});
 });
 it('rejects zero, negative, fractional-cent and non-numeric amounts',()=>{
  for(const amount of ['','0','0.00','-5','1.234','abc','1e3'])expect(capitalCommand({...form,amount},today)).toHaveProperty('error');
 });
 it('rejects future, malformed and missing dates',()=>{
  for(const date of ['','2026-12-17','12/01/2026','2026-13-40'])expect(capitalCommand({...form,date},today)).toHaveProperty('error');
  expect(capitalCommand({...form,date:today},today)).toHaveProperty('command');
 });
 it('requires a reason within the limit',()=>{
  expect(capitalCommand({...form,reason:'   '},today)).toHaveProperty('error');
  expect(capitalCommand({...form,reason:'x'.repeat(1001)},today)).toHaveProperty('error');
  expect(capitalCommand({...form,reason:'x'.repeat(1000)},today)).toHaveProperty('command');
 });
});
