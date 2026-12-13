import {beforeEach,describe,expect,it,vi} from 'vitest';
import {renderToStaticMarkup} from 'react-dom/server';
import {QueryClient,QueryClientProvider} from '@tanstack/react-query';
import {ManualTopupsPage,TopupFacts} from './ManualTopupsPage';
import type {TopupDetail} from '../api/manualTopups';
const me={id:'staff',permissions:['treasury.manage']};
vi.mock('../auth/auth',()=>({useMe:()=>me}));
beforeEach(()=>{me.permissions=['treasury.manage'];});
function render(enabled=true){
 const client=new QueryClient({defaultOptions:{queries:{retry:false,staleTime:Infinity}}});
 client.setQueryData(['topup-options','staff'],{enabled,ownerApprovalCents:'1000000',receivingAccounts:['SYNTHETIC-ACCOUNT']});
 client.setQueryData(['topups','staff','pending',null],{items:[{id:'a',partyNumber:'P-1',partyName:'Synthetic party',amountCents:'2500000',receivingAccountRef:'SYNTHETIC-ACCOUNT',bankReference:'TRX-1',receivedOn:'2026-12-01',status:'pending',version:1,recordedBy:'staff',recordedAt:'2026-12-14T00:00:00Z',reversed:false}],nextCursor:null});
 client.setQueryData(['topup-reversals','staff'],{items:[{id:'r',topupId:'a',partyName:'Reversal party',partyNumber:'P-2',amountCents:'700',bankReference:'TRX-9',requestedByYou:true,insufficientFunds:true}]});
 return renderToStaticMarkup(<QueryClientProvider client={client}><ManualTopupsPage/></QueryClientProvider>);
}
const entry:TopupDetail={id:'a',partyNumber:'P-1',partyName:'Synthetic party',partyLegalName:'Synthetic Person',payerName:'Synthetic Person',payerNameConfirmed:false,amountCents:'2500000',receivingAccountRef:'SYNTHETIC-ACCOUNT',bankReference:'TRX-1',receivedOn:'2026-12-01',status:'pending',version:1,recordedBy:'staff',recordedAt:'2026-12-14T00:00:00Z',proofMimeType:'application/pdf',decidedAt:null,decisionReason:null,reversed:false,recordedByYou:false,ownerApprovalRequired:true,canDecide:true,canApprove:false,blockedReason:null};
describe('bank top-ups',()=>{
 it('lists entries in dollars and offers recording',()=>{
  const html=render();expect(html).toContain('USD 25,000.00');expect(html).toContain('Record a bank transfer');expect(html).toContain('You');
 });
 it('lists reversals waiting for approval',()=>{
  const html=render();expect(html).toContain('Reversals waiting for approval');expect(html).toContain('requested by you');expect(html).toContain('Wallet is short');
 });
 it('offers no recording while switched off',()=>{
  const html=render(false);expect(html).toContain('Switched off');expect(html).not.toContain('Record a bank transfer');
 });
 it('shows nothing without the treasury permission',()=>{
  me.permissions=['bank.verify'];
  const html=render();expect(html).toContain('do not have permission');expect(html).not.toContain('Synthetic party');
 });
 it('says why the current person cannot approve',()=>{
  expect(renderToStaticMarkup(<TopupFacts entry={{...entry,recordedByYou:true,canDecide:false}}/>)).toContain('A different staff member');
  expect(renderToStaticMarkup(<TopupFacts entry={entry}/>)).toContain('Only the owner can approve');
 });
});
