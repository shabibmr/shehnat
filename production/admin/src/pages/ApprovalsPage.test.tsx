import {describe,expect,it,vi} from 'vitest';
import {renderToStaticMarkup} from 'react-dom/server';
import {MemoryRouter} from 'react-router';
import {QueryClient,QueryClientProvider} from '@tanstack/react-query';
import {ApprovalsPage} from './ApprovalsPage';
import type {ApprovalRequest} from '../api/endpoints';
vi.mock('../auth/auth',()=>({useMe:()=>({id:'staff',permissions:['application.review']})}));
const item:ApprovalRequest={id:'request-1',subject_type:'identity_kyc',status:'pending',current_step_id:'step',assigned_to:null,version:1};
function render(items:ApprovalRequest[]){
 const client=new QueryClient({defaultOptions:{queries:{retry:false,staleTime:Infinity}}});
 client.setQueryData(['approvals'],{items});
 return renderToStaticMarkup(<MemoryRouter><QueryClientProvider client={client}><ApprovalsPage/></QueryClientProvider></MemoryRouter>);
}
describe('approval queue',()=>{
 it('renders an empty queue',()=>expect(render([])).toContain('Nothing is waiting for review.'));
 it('offers assignment but not opening an unassigned request',()=>{
  const html=render([item]);expect(html).toContain('Assign to me');expect(html).not.toContain('Open review');
 });
 it('allows the current reviewer to open a request',()=>{
  const html=render([{...item,assigned_to:'staff'}]);expect(html).toContain('Open review');expect(html).toContain('/kyc/request-1');
 });
 it('does not offer opening another reviewer’s request',()=>{
  expect(render([{...item,assigned_to:'other'}])).not.toContain('Open review');
 });
});
