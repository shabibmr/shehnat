import {beforeEach,describe,expect,it,vi} from 'vitest';
import {renderToStaticMarkup} from 'react-dom/server';
import {QueryClient,QueryClientProvider} from '@tanstack/react-query';
import {BankAccountFacts,BankAccountsPage} from './BankAccountsPage';
const me={id:'staff',permissions:['bank.verify']};
vi.mock('../auth/auth',()=>({useMe:()=>me}));
beforeEach(()=>{me.permissions=['bank.verify'];});
function render(){
 const client=new QueryClient({defaultOptions:{queries:{retry:false,staleTime:Infinity}}});
 client.setQueryData(['bank-accounts','staff','pending',null],{items:[{id:'a',partyNumber:'P-1',partyName:'Synthetic party',bankName:'Synthetic Bank',bankCountry:'India',lastFour:'3456',status:'pending',version:1,submittedAt:'2026-12-14T00:00:00Z'}],nextCursor:null});
 return renderToStaticMarkup(<QueryClientProvider client={client}><BankAccountsPage/></QueryClientProvider>);
}
describe('bank account verification',()=>{
 it('lists waiting accounts by last four digits only',()=>{
  const html=render();expect(html).toContain('Synthetic party');expect(html).toContain('3456');expect(html).not.toContain('IBAN');
 });
 it('shows nothing without the bank permission',()=>{
  me.permissions=['treasury.manage'];
  const html=render();expect(html).toContain('do not have permission');expect(html).not.toContain('Synthetic party');
 });
 it('shows the full number and a removed marker in the opened account',()=>{
  const html=renderToStaticMarkup(<BankAccountFacts account={{id:'a',partyNumber:'P-1',partyName:'Synthetic party',partyLegalName:'Synthetic Person',bankName:'Synthetic Bank',bankBranch:'Synthetic Main Branch',bankCountry:'India',accountHolderName:'Synthetic Person',swiftCode:'ABCDINAA',lastFour:'3456',status:'pending',version:1,isActive:false,decisionReason:null,submittedAt:'2026-12-14T00:00:00Z',accountNumber:'0001113456',iban:null,proofMimeType:'application/pdf'}}/>);
  expect(html).toContain('Synthetic Main Branch');expect(html).toContain('0001113456');expect(html).toContain('Removed by the party');
 });
});
