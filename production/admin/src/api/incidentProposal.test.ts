import {afterEach,expect,it,vi} from 'vitest';
import {buildIncidentIntent,decodeIncidentIntent,proposeIncident} from './incidentProposal';
const id='01900000-0000-7000-8000-000000000001',key='01900000-0000-7000-8000-000000000002';
afterEach(()=>vi.unstubAllGlobals());
it('requires evidence and exactly the allowed proposal combinations',()=>{
 expect(buildIncidentIntent(id,key,'delay',undefined,'delay',id).body.proposedOutcome).toBeUndefined();
 expect(buildIncidentIntent(id,key,'lost','write_off','loss',id).body.proposedOutcome).toBe('write_off');
 expect(()=>buildIncidentIntent(id,key,'delay','resale','delay',id)).toThrow();
 expect(()=>buildIncidentIntent(id,key,'unpaid',undefined,'unpaid',id)).toThrow();
 expect(()=>buildIncidentIntent(id,key,'lost','write_off','loss','bad')).toThrow();
});
it('recovers the original idempotent proposal without a resolution command',async()=>{
 const x=buildIncidentIntent(id,key,'seized','resale','review',id),f=vi.fn(async(_path:string,_init?:RequestInit)=>Response.json({id,status:'reported',version:1,replayed:false}));vi.stubGlobal('fetch',f);
 await proposeIncident(x);await proposeIncident(decodeIncidentIntent(JSON.parse(JSON.stringify(x)),id));
 expect(f.mock.calls[0]).toEqual(f.mock.calls[1]);expect(f).toHaveBeenCalledWith(`/api/v1/shipments/${id}/incidents`,expect.objectContaining({method:'POST',body:JSON.stringify(x.body),headers:expect.objectContaining({'Idempotency-Key':key})}));
});
