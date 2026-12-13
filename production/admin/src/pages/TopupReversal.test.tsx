import {describe,expect,it,vi} from 'vitest';
import {renderToStaticMarkup} from 'react-dom/server';
import {QueryClient,QueryClientProvider} from '@tanstack/react-query';
import {TopupReversal} from './TopupReversal';
import type {ReversalState} from '../api/manualTopups';
vi.mock('../auth/auth',()=>({useMe:()=>({id:'staff',permissions:['treasury.manage']})}));
const base:ReversalState={topupId:'a',reversedAt:null,id:null,status:null,version:null,reason:null,decisionReason:null,requestedByYou:false,
 insufficientFunds:false,ownerApprovalRequired:false,canRequest:true,canDecide:false,canApprove:false};
function render(change:Partial<ReversalState>={}){
 const client=new QueryClient({defaultOptions:{queries:{retry:false,staleTime:Infinity}}});
 client.setQueryData(['topup-reversal','staff','a'],{...base,...change});
 return renderToStaticMarkup(<QueryClientProvider client={client}><TopupReversal topupId="a" amountCents="500" partyName="Synthetic party"/></QueryClientProvider>);
}
const pending:Partial<ReversalState>={id:'r',status:'pending',version:1,reason:'Wrong party',canRequest:false};
describe('top-up reversal',()=>{
 it('lets staff ask for a reversal',()=>{const html=render();expect(html).toContain('Ask to reverse');expect(html).not.toContain('Approve reversal');});
 it('offers the requester no decision',()=>{
  const html=render({...pending,requestedByYou:true});expect(html).toContain('A different staff member');expect(html).not.toContain('Approve reversal');
 });
 it('offers a second person the decision',()=>{expect(render({...pending,canDecide:true,canApprove:true})).toContain('Approve reversal');});
 it('explains a spent credit',()=>{expect(render({...pending,canDecide:true,insufficientFunds:true})).toContain('Take it to the owner');});
 it('shows a completed reversal',()=>{expect(render({canRequest:false,status:'approved',reversedAt:'2026-12-14T00:00:00Z'})).toContain('has been reversed');});
});
