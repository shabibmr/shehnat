import {beforeEach,describe,expect,it,vi} from 'vitest';
import {renderToStaticMarkup} from 'react-dom/server';
import {QueryClient,QueryClientProvider} from '@tanstack/react-query';
import {WithdrawalPayout,commandBody} from './WithdrawalPayout';
import type {PayoutDetail} from '../api/manualPayouts';
const me={id:'staff',permissions:['treasury.manage','bank.verify']};
vi.mock('../auth/auth',()=>({useMe:()=>me}));
beforeEach(()=>{me.permissions=['treasury.manage','bank.verify'];});
const base:PayoutDetail={id:'w',status:'approved',version:2,amountCents:'250000',enabled:true,partyNumber:'P-1',partyName:'Synthetic party',partyLegalName:'Synthetic Person',
 bankAccountId:'b',bankVersion:3,bankName:'Synthetic Bank',lastFour:'3456',blockedReason:null,bankReference:null,sentOn:null,sentAt:null,sentByYou:false,claimedAt:null,claimedByYou:false,proofMimeType:null,
 failureReason:null,failedByYou:false,confirmedAt:null,canClaim:true,canRelease:false,canRecordSent:false,canRecordFailure:false,canDismissFailure:false,canConfirm:false,canCancel:false};
function render(change:Partial<PayoutDetail>={}){
 const client=new QueryClient({defaultOptions:{queries:{retry:false,staleTime:Infinity}}});
 client.setQueryData(['payout','staff','w'],{...base,...change});
 return renderToStaticMarkup(<QueryClientProvider client={client}><WithdrawalPayout id="w"/></QueryClientProvider>);
}
describe('withdrawal payout',()=>{
 it('asks for a claim first, without revealing the account',()=>{
  const html=render();expect(html).toContain('USD 2,500.00');expect(html).toContain('Claim to pay');expect(html).toContain('Show destination account');
  expect(html).not.toContain('IBAN');expect(html).not.toContain('Record as sent');
 });
 it('lets the claimant record the transfer or release the claim',()=>{
  const html=render({status:'processing',claimedByYou:true,canClaim:false,canRecordSent:true,canRelease:true});
  expect(html).toContain('Record as sent');expect(html).toContain('Release claim');
 });
 it('warns others off a claimed payout',()=>{
  expect(render({status:'processing',canClaim:false})).toContain('Another staff member has claimed');
 });
 it('tells the sender that someone else must confirm',()=>{
  const html=render({status:'processing',sentOn:'2026-12-01',claimedByYou:true,sentByYou:true,canClaim:false,canRecordFailure:true});
  expect(html).toContain('A different staff member');expect(html).not.toContain('Confirm outcome');
 });
 it('offers confirmation to a second person',()=>{
  expect(render({status:'processing',sentOn:'2026-12-01',canClaim:false,canConfirm:true})).toContain('Confirm outcome');
 });
 it('offers hold release only when the server allows cancellation',()=>{
  expect(render()).not.toContain('Cancel and release hold');
  expect(render({canCancel:true})).toContain('This does not pay the bank');
 });
 it('warns against sending to a changed destination',()=>{
  expect(render({blockedReason:'destination_changed',canClaim:false})).toContain('Do not send money');
 });
 it('shows nothing without the treasury permission',()=>{
  me.permissions=['bank.verify'];expect(render()).toBe('');
 });
});

describe('payout command body',()=>{
 it('sends no reason to claim or confirm, because the server refuses an empty one',()=>{
  expect(commandBody(2,'claim','')).toEqual({version:2,action:'claim'});
  expect(commandBody(4,'confirm','')).toEqual({version:4,action:'confirm'});
 });
 it('sends the trimmed reason with the other steps',()=>{
  for(const action of ['release','failed','dismiss_failure'] as const)
   expect(commandBody(3,action,' Returned ')).toEqual({version:3,action,reason:'Returned'});
 });
});
