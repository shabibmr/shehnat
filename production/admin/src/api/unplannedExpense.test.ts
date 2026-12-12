import {afterEach,expect,it,vi} from 'vitest';
import {buildExpenseIntent,decodeExpenseIntent,proposeUnplannedExpense} from './unplannedExpense';
const id='01900000-0000-7000-8000-000000000001',key='01900000-0000-7000-8000-000000000002';
afterEach(()=>vi.unstubAllGlobals());
it('preserves exact cents, validates range and forbids a Step on unplanned expenses',()=>{
 const x=buildExpenseIntent(id,key,id,' Expense ','12.34',id);expect(x.body.amountCents).toBe('1234');expect(x.body.description).toBe('Expense');
 for(const a of ['0','-1','0.001','10000000.01'])expect(()=>buildExpenseIntent(id,key,id,'Expense',a,id)).toThrow();
 expect(()=>decodeExpenseIntent({...x,body:{...x.body,stepId:id}},id)).toThrow();
 expect(()=>decodeExpenseIntent(x,key)).toThrow();
});
it('reuses exact saved payload and idempotency key',async()=>{
 const x=buildExpenseIntent(id,key,id,'Expense','12.34',id),f=vi.fn(async(_path:string,_init?:RequestInit)=>Response.json({id,status:'proposed',version:1,replayed:false}));vi.stubGlobal('fetch',f);
 await proposeUnplannedExpense(x);await proposeUnplannedExpense(decodeExpenseIntent(JSON.parse(JSON.stringify(x)),id));
 expect(f.mock.calls[0]).toEqual(f.mock.calls[1]);expect(f).toHaveBeenCalledWith(`/api/v1/shipments/${id}/expenses`,expect.objectContaining({method:'POST',body:JSON.stringify(x.body),headers:expect.objectContaining({'Idempotency-Key':key})}));
});
