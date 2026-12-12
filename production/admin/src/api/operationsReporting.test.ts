import {expect,it} from 'vitest';
import {decodeOperationsOverview,decodeOperationsActivity} from './operationsReporting';
const asOf='2026-12-12T00:00:00Z';
it('preserves exact count strings and incomplete amendment coverage',()=>{
 const v={asOf,liveListings:'9007199254740993',shipmentStages:{'1':'2'},expenseStatuses:{proposed:'3'},amendmentAware:false};
 expect(decodeOperationsOverview(v)).toEqual(v);expect(()=>decodeOperationsOverview({...v,liveListings:2})).toThrow();
 const a={asOf,amendmentAware:true,dateBasis:'created_at_utc',effectiveStepBasis:'current_approved_shipments_created_in_window',executionActions:{start:'2'},expenseCurrentStatuses:{approved:'1'},amendmentActions:{approve:'1'},incidentActions:{report:'2'},effectiveStepCurrentStatuses:{pending:'3'}};
 expect(decodeOperationsActivity(a)).toEqual(a);expect(()=>decodeOperationsActivity({...a,amendmentAware:false})).toThrow();expect(()=>decodeOperationsActivity({...a,dateBasis:'posted_at_utc'})).toThrow();
});
