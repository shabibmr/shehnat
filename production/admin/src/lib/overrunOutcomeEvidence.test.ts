import {expect,it,vi} from 'vitest';
import {verifyOverrunCommand,verifyOverrunOutcome,verifyAndRunOverrun} from './overrunOutcomeEvidence';
import {overrun,type RecoveryCommand} from '../api/overrun';
const id=(n:number)=>'01900000-0000-7000-8000-'+String(n).padStart(12,'0');
const payload={version:3,action:'approve' as const,reason:'exact review'};
const pending:RecoveryCommand={id:id(1),kind:'decision',target_id:id(2),payload,created_at:'2026-12-13T00:00:00Z',completed_at:null,version:1,outcome:null};
const outcome={id:id(2),status:'approved',version:4,shortfallCents:'100',replayed:false};
const terminal:RecoveryCommand={...pending,version:2,completed_at:'2026-12-13T00:00:01Z',outcome};
it('requires a unique exact actor-scoped journal identity and payload',()=>{
 expect(verifyOverrunCommand([pending],pending.id,'decision',pending.target_id,payload)).toEqual(pending);
 for(const rows of [[],[pending,pending],[{...pending,target_id:id(3)}],[{...pending,payload:{...payload,reason:'changed'}}],[{...pending,version:2}]])expect(()=>verifyOverrunCommand(rows,pending.id,'decision',pending.target_id,payload)).toThrow();
});
it('verifies terminal exact cents and response fields without treating replay metadata as a new movement',()=>{
 const r=verifyOverrunCommand([terminal],pending.id,'decision',pending.target_id,payload);
 expect(()=>verifyOverrunOutcome(r,{...outcome,replayed:true})).not.toThrow();
 expect(()=>verifyOverrunOutcome(r,{...outcome,shortfallCents:'101'})).toThrow();
 expect(()=>verifyOverrunOutcome(pending,outcome)).toThrow();
 expect(()=>verifyOverrunCommand([{...terminal,outcome:{...outcome,id:id(3)}}],pending.id,'decision',pending.target_id,payload)).toThrow();
});
it('does not run an already recorded or abandoned command and leaves absent evidence unresolved',async()=>{
 const prepare=vi.spyOn(overrun,'prepare').mockResolvedValue({id:pending.id,outcome});
 const commands=vi.spyOn(overrun,'commands').mockResolvedValue({items:[terminal],hasMore:false});
 const run=vi.spyOn(overrun,'run');
 try{
  expect(await verifyAndRunOverrun('saved','decision',pending.target_id,payload,()=>{})).toEqual(outcome);
  expect(run).not.toHaveBeenCalled();
  const abandoned={id:pending.id,status:'abandoned',version:2,reason:'Operator abandoned',replayed:false};
  prepare.mockResolvedValue({id:pending.id,outcome:abandoned});
  commands.mockResolvedValue({items:[{...terminal,outcome:abandoned}],hasMore:false});
  expect(await verifyAndRunOverrun('saved','decision',pending.target_id,payload,()=>{})).toEqual(abandoned);
  expect(run).not.toHaveBeenCalled();
  commands.mockResolvedValue({items:[],hasMore:false});
  await expect(verifyAndRunOverrun('saved','decision',pending.target_id,payload,()=>{})).rejects.toThrow();
  expect(run).not.toHaveBeenCalled();
 }finally{prepare.mockRestore();commands.mockRestore();run.mockRestore();}
});
