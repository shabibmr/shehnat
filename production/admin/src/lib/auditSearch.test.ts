import {describe,it,expect} from 'vitest';
import {normalizeAuditFilters,canExportAuditInterval} from './auditSearch';
const empty={action:'',entityType:'',entityId:'',from:'',to:''};
describe('audit filter and export interval',()=>{
 it('normalizes exact filters and UTC-exclusive dates',()=>{
  expect(normalizeAuditFilters({...empty,action:' audit.export ',from:'2026-12-01',to:'2026-12-02'})).toEqual({...empty,action:'audit.export',from:'2026-12-01T00:00:00Z',to:'2026-12-02T00:00:00Z'});
 });
 it('rejects invalid UUID, impossible dates, reversed and equal dates',()=>{
  for(const draft of [{...empty,entityId:'bad'},{...empty,from:'2026-02-30'},{...empty,from:'2026-12-02',to:'2026-12-01'},{...empty,from:'2026-12-01',to:'2026-12-01'}])expect(normalizeAuditFilters(draft)).toBeNull();
 });
 it('allows exactly 31 days, not 32 days or missing bounds',()=>{
  const interval=(from:string,to:string)=>normalizeAuditFilters({...empty,from,to})!;
  expect(canExportAuditInterval(interval('2026-12-01','2027-01-01'))).toBe(true);
  expect(canExportAuditInterval(interval('2026-12-01','2027-01-02'))).toBe(false);
  expect(canExportAuditInterval(interval('','2027-01-01'))).toBe(false);
 });
});
