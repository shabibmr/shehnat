import {afterEach,describe,expect,it,vi} from 'vitest';
import {decodeAmendmentRead,readShipmentAmendments,decodeAmendmentItem,snapshotTotal} from './amendmentRead';
import {setTokenProvider} from './client';
const shipmentId='01900000-0000-7000-8000-000000000001',stepId='01900000-0000-7000-8000-000000000002';
const fixture={shipmentId,planRevision:2,effectiveCycleDays:5,operationsTakeover:false,executionEnabled:false,schedule:{fundedAt:null,revisedExpectedAt:null,late:false},effectivePlan:{steps:[{id:stepId,name:'Load',sequenceNo:1,ownerKind:'operations',ownerUserId:null,durationDays:5,costCents:'9007199254740993',requiredDocuments:['invoice']}]},stepSchedule:[{stepId,plannedEndAt:null,startedAt:null,expectedEndAt:'2026-12-01T00:00:00Z',late:true}],items:[],incidents:[],hasMore:false,incidentsHasMore:true};
afterEach(()=>{vi.unstubAllGlobals();setTokenProvider(async()=>null);});
describe('read-only effective shipment projection',()=>{
 it('preserves server-reported lateness, exact cents, effective revision and independent paging',()=>{const x=decodeAmendmentRead(fixture,shipmentId);expect(x.plan[0]?.costCents).toBe('9007199254740993');expect(x.deadlines[0]?.late).toBe(true);expect(x.planRevision).toBe(2);expect(x.incidentsHasMore).toBe(true);expect(x.executionEnabled).toBe(false);});
 it('rejects another shipment, mismatched or duplicate Steps, unsafe cents and malformed dates',()=>{expect(()=>decodeAmendmentRead({...fixture,shipmentId:stepId},shipmentId)).toThrow();expect(()=>decodeAmendmentRead({...fixture,stepSchedule:[{...fixture.stepSchedule[0],stepId:shipmentId}]},shipmentId)).toThrow();expect(()=>decodeAmendmentRead({...fixture,stepSchedule:[...fixture.stepSchedule,...fixture.stepSchedule]},shipmentId)).toThrow();expect(()=>decodeAmendmentRead({...fixture,effectivePlan:{steps:[{...fixture.effectivePlan.steps[0],costCents:9007199254740992}]}},shipmentId)).toThrow();expect(()=>decodeAmendmentRead({...fixture,stepSchedule:[{...fixture.stepSchedule[0],expectedEndAt:'bad'}]},shipmentId)).toThrow();});
 it('reads the bounded authorized endpoint without any command or retry',async()=>{const f=vi.fn(async(_path:string,_init?:RequestInit)=>Response.json(fixture));vi.stubGlobal('fetch',f);setTokenProvider(async()=> 'synthetic-token');await readShipmentAmendments(shipmentId,100);expect(f).toHaveBeenCalledWith(`/api/v1/shipments/${shipmentId}/amendments?offset=100`,expect.objectContaining({method:'GET',cache:'no-store',headers:expect.objectContaining({Authorization:'Bearer synthetic-token'})}));await expect(readShipmentAmendments(shipmentId,100001)).rejects.toThrow();expect(f).toHaveBeenCalledTimes(1);});
});

it('decodes immutable before/after snapshots and checks exact total changes',()=>{
 const before={steps:[{...fixture.effectivePlan.steps[0],stageId:shipmentId,verificationRequired:true}]};
 const after={steps:[{...before.steps[0],costCents:'9007199254740994'}]};
 const item={id:stepId,kind:'cost',status:'proposed',version:1,base_revision:2,applied_revision:null,changes_cost:true,reason:'review',decision_reason:null,created_at:'2026-12-01T00:00:00Z',evidence_version_id:shipmentId,reviewer_id:null,finance_id:null,before_snapshot:before,after_snapshot:after};
 const x=decodeAmendmentItem(item);expect(snapshotTotal(x.before)).toBe('9007199254740993');expect(snapshotTotal(x.after)).toBe('9007199254740994');expect(x.before[0]?.verificationRequired).toBe(true);
 expect(()=>decodeAmendmentItem({...item,changes_cost:false})).toThrow();
 expect(()=>decodeAmendmentItem({...item,after_snapshot:{steps:[...after.steps,...after.steps]}})).toThrow();
});
