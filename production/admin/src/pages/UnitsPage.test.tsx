import {describe,expect,it,vi} from 'vitest';
import {renderToStaticMarkup} from 'react-dom/server';
import {QueryClient,QueryClientProvider} from '@tanstack/react-query';
import {UnitsPage} from './UnitsPage';
import {emptyUnit,unitProblem} from '../lib/masterPolicy';
const me={id:'staff',canReopenRegistrations:true,permissions:['settings.manage']};
vi.mock('../auth/auth',()=>({useMe:()=>me}));
function render(owner=true){
 me.canReopenRegistrations=owner;
 const client=new QueryClient({defaultOptions:{queries:{retry:false,staleTime:Infinity}}});
 client.setQueryData(['units'],{items:[{id:'u',code:'bag',name:'Synthetic bag',is_active:false,version:1}]});
 return renderToStaticMarkup(<QueryClientProvider client={client}><UnitsPage/></QueryClientProvider>);
}
describe('units page',()=>{
 it('lists units with their status',()=>{
  const html=render();
  for(const text of ['Synthetic bag','Inactive','Add unit'])expect(html).toContain(text);
 });
 it('shows nothing to staff who are not the owner',()=>{
  const html=render(false);
  expect(html).toContain('Owner access required');
  expect(html).not.toContain('Synthetic bag');
 });
 it('names the first problem with a draft',()=>{
  expect(unitProblem({...emptyUnit,code:'bag',name:'Bag'})).toBeNull();
  for(const bad of [{code:'Bag'},{name:' '},{name:'x'.repeat(41)}])expect(unitProblem({code:'bag',name:'Bag',active:true,...bad})).not.toBeNull();
 });
});
