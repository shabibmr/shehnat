import {describe,expect,it,vi} from 'vitest';
import {renderToStaticMarkup} from 'react-dom/server';
import {QueryClient,QueryClientProvider} from '@tanstack/react-query';
import {PortsPage} from './PortsPage';
import {emptyPort,portProblem} from '../lib/masterPolicy';
const me={id:'staff',canReopenRegistrations:true,permissions:['settings.manage']};
vi.mock('../auth/auth',()=>({useMe:()=>me}));
function render(owner=true){
 me.canReopenRegistrations=owner;
 const client=new QueryClient({defaultOptions:{queries:{retry:false,staleTime:Infinity}}});
 client.setQueryData(['ports'],{items:[{id:'p',code:'INMUN',name:'Synthetic port',country_id:'c',is_active:true,version:1}]});
 client.setQueryData(['meta','countries'],{items:[{id:'c',name:'India'}]});
 return renderToStaticMarkup(<QueryClientProvider client={client}><PortsPage/></QueryClientProvider>);
}
describe('ports page',()=>{
 it('lists ports with their country',()=>{
  const html=render();
  for(const text of ['Synthetic port','INMUN','India','Add port'])expect(html).toContain(text);
 });
 it('shows nothing to staff who are not the owner',()=>{
  const html=render(false);
  expect(html).toContain('Owner access required');
  expect(html).not.toContain('Synthetic port');
 });
 it('names the first problem with a draft',()=>{
  const valid={...emptyPort,code:'INMUN',name:'Mundra',countryId:'c'};
  expect(portProblem(valid)).toBeNull();
  for(const bad of [{code:'inmun'},{name:' '},{countryId:''}])expect(portProblem({...valid,...bad})).not.toBeNull();
 });
});
