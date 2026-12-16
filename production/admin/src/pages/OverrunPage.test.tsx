import {describe,it,expect,vi} from 'vitest';
import {renderToStaticMarkup} from 'react-dom/server';
import {allowedActions,type OverrunQuote} from '../api/overrun';
import {QueryClient,QueryClientProvider} from '@tanstack/react-query';
import {QuoteAmounts,RecoveryPanel,decodeProposalIntent,decodeDecisionIntent} from './OverrunPage';
vi.mock('../auth/auth',()=>({useMe:vi.fn()}));
const quote:OverrunQuote={listingId:'listing',listingVersionId:'revision',expenseId:'expense',expenseVersion:2,amountCents:'9007199254740993',budgetExcessCents:'1',proceedsCents:'200',shortfallCents:'100',availableCapitalCents:'0',executionEnabled:false,quoteDigest:'a'.repeat(64),shipmentId:'shipment',canPropose:true};
describe('overrun safeguards',()=>{
 it('renders integer cents without rounding or editable amounts',()=>{const html=renderToStaticMarkup(<QuoteAmounts quote={quote}/>);expect(html).toContain('USD 90,071,992,547,409.93');expect(html).toContain('USD 1.00');expect(html).not.toContain('<input')});
 it('blocks approval and execution with closed gates',()=>{expect(allowedActions('proposed',false,true)).toEqual(['reject','cancel']);expect(allowedActions('approved',false,true)).toEqual(['cancel'])});
 it('requires finance permission and valid lifecycle',()=>{expect(allowedActions('proposed',true,false)).toEqual([]);expect(allowedActions('executed',true,true)).toEqual([]);expect(allowedActions('approved',true,true)).toEqual(['execute','cancel'])});
});

describe('server command recovery rendering',()=>{
 function renderCommands(items:unknown[]){
  const client=new QueryClient({defaultOptions:{queries:{retry:false}}});
  client.setQueryData(['overrun-commands',0],{items,hasMore:false});
  return renderToStaticMarkup(<QueryClientProvider client={client}><RecoveryPanel onDone={()=>{}}/></QueryClientProvider>);
 }
 const command={id:'command',kind:'proposal',target_id:'expense',payload:{reason:'Original evidence'},created_at:'2026-01-01',version:1,outcome:null};
 it('offers retry and abandonment only for unresolved commands',()=>{
  const html=renderCommands([command]);
  expect(html).toContain('Retry recorded command');
  expect(html).toContain('Abandon unresolved command');
  expect(html).toContain('Original evidence');
 });
 it('does not offer execution for abandoned or completed commands',()=>{
  const html=renderCommands([{...command,version:2,outcome:{status:'abandoned',reason:'Stale quote'}},{...command,id:'complete',version:2,outcome:{status:'executed',id:'request',shortfallCents:'123'}}]);
  expect(html).toContain('Stale quote');
  expect(html).toContain('USD 1.23');
  expect(html).not.toContain('Retry recorded command');
  expect(html).not.toContain('Abandon unresolved command');
 });
});


describe('saved financial intent validation',()=>{
 const expense='00000000-0000-0000-0000-000000000001',document='00000000-0000-0000-0000-000000000002';
 const intent={key:'synthetic-original',expense,payload:{quoteDigest:'a'.repeat(64),expenseVersion:2,reason:'Original reason',documentVersionId:document}};
 it('restores only the exact original proposal and expense',()=>{
  expect(decodeProposalIntent(intent,expense)).toEqual(intent);
  expect(()=>decodeProposalIntent(intent,document)).toThrow();
  expect(()=>decodeProposalIntent({...intent,payload:null},expense)).toThrow();
  expect(()=>decodeProposalIntent({...intent,payload:{...intent.payload,expenseVersion:0}},expense)).toThrow();
  expect(()=>decodeProposalIntent({...intent,payload:{...intent.payload,quoteDigest:'unknown'}},expense)).toThrow();
  expect(()=>decodeProposalIntent({...intent,payload:{...intent.payload,documentVersionId:'foreign-invalid'}},expense)).toThrow();
  expect(()=>decodeProposalIntent(null,expense)).toThrow();
 });
 it('rejects malformed decisions instead of creating a fresh recovery key',()=>{
  const decision={key:'synthetic-decision',version:3,action:'approve',reason:'Original decision'};
  expect(decodeDecisionIntent(decision)).toEqual(decision);
  for(const invalid of [{...decision,action:'unknown'},{...decision,version:1.5},{...decision,reason:' '},{...decision,key:'not valid'},null])expect(()=>decodeDecisionIntent(invalid)).toThrow();
 });
});
