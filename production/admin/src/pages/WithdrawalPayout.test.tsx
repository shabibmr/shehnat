import {beforeEach,describe,expect,it,vi} from 'vitest';
import {renderToStaticMarkup} from 'react-dom/server';
import {QueryClient,QueryClientProvider} from '@tanstack/react-query';
import {WithdrawalPayout} from './WithdrawalPayout';
import type {PayoutDetail} from '../api/manualPayouts';
const me={id:'staff',permissions:['treasury.manage','bank.verify']};
vi.mock('../auth/auth',()=>({useMe:()=>me}));
beforeEach(()=>{me.permissions=['treasury.manage','bank.verify'];});
const base:PayoutDetail={id:'w',status:'approved',version:2,amountCents:'250000',enabled:true,partyNumber:'P-1',partyName:'Synthetic party',partyLegalName:'Synthetic Person',
 bankAccountId:'b',bankName:'Synthetic Bank',lastFour:'3456',blockedReason:null,bankReference:null,sentOn:null,sentAt:null,sentByYou:false,proofMimeType:null,
 failureReason:null,failedByYou:false,confirmedAt:null,canRecordSent:true,canRecordFailure:false,canDismissFailure:false,canConfirm:false};
function render(change:Partial<PayoutDetail>={}){
 const client=new QueryClient({defaultOptions:{queries:{retry:false,staleTime:Infinity}}});
 client.setQueryData(['payout','staff','w'],{...base,...change});
 return renderToStaticMarkup(<QueryClientProvider client={client}><WithdrawalPayout id="w"/></QueryClientProvider>);
}
describe('withdrawal payout',()=>{
 it('asks for the transfer on an approved withdrawal without revealing the account',()=>{
  const html=render();expect(html).toContain('USD 2,500.00');expect(html).toContain('Record as sent');expect(html).toContain('Show destination account');
  expect(html).not.toContain('IBAN');expect(html).not.toContain('Confirm outcome');
 });
 it('tells the sender that someone else must confirm',()=>{
  const html=render({status:'processing',sentByYou:true,canRecordFailure:true});
  expect(html).toContain('A different staff member');expect(html).not.toContain('Confirm outcome');
 });
 it('offers confirmation to a second person',()=>{
  expect(render({status:'processing',canRecordSent:false,canConfirm:true})).toContain('Confirm outcome');
 });
 it('warns against sending to a changed destination',()=>{
  expect(render({blockedReason:'destination_changed',canRecordSent:false})).toContain('Do not send money');
 });
 it('shows nothing without the treasury permission',()=>{
  me.permissions=['bank.verify'];expect(render()).toBe('');
 });
});
