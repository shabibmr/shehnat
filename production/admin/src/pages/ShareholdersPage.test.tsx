import {describe,expect,it,vi} from 'vitest';
import {renderToStaticMarkup} from 'react-dom/server';
import {QueryClient,QueryClientProvider} from '@tanstack/react-query';
import {ShareholdersPage} from './ShareholdersPage';
const me={id:'staff',canReopenRegistrations:true};
vi.mock('../auth/auth',()=>({useMe:()=>me}));
function render(owner=true){
 me.canReopenRegistrations=owner;
 const client=new QueryClient({defaultOptions:{queries:{retry:false,staleTime:Infinity}}});
 client.setQueryData(['shareholders',0],{hasMore:false,items:[
  {id:'a',display_name:'Active holder',shareholder_status:'active',version:2,eligible:true},
  {id:'b',display_name:'Eligible candidate',shareholder_status:'none',version:0,eligible:true},
 ]});
 return renderToStaticMarkup(<QueryClientProvider client={client}><ShareholdersPage/></QueryClientProvider>);
}
describe('shareholders page capital recording',()=>{
 it('offers capital recording only for an active shareholder',()=>{
  const html=render();
  expect(html).toContain('Active holder');
  expect(html.match(/Record capital/g)).toHaveLength(1);
 });
 it('shows nothing to staff who are not the owner',()=>{
  const html=render(false);
  expect(html).toContain('Owner access required');
  expect(html).not.toContain('Record capital');
 });
});
