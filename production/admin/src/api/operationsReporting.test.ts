import {expect,it} from 'vitest';
import {decodeOperationsOverview,decodeOperationsActivity} from './operationsReporting';
const asOf='2026-12-12T00:00:00Z';
it('preserves exact count strings and incomplete amendment coverage',()=>{
 const v={asOf,liveListings:'9007199254740993',shipmentStages:{'1':'2'},expenseStatuses:{proposed:'3'},amendmentAware:false};
 expect(decodeOperationsOverview(v)).toEqual(v);expect(()=>decodeOperationsOverview({...v,liveListings:2})).toThrow();
 const a={asOf,amendmentAware:false,dateBasis:'created_at_utc',executionActions:{start:'2'},expenseCurrentStatuses:{approved:'1'}};
 expect(decodeOperationsActivity(a)).toEqual(a);expect(()=>decodeOperationsActivity({...a,amendmentAware:true})).toThrow();expect(()=>decodeOperationsActivity({...a,dateBasis:'posted_at_utc'})).toThrow();
});
