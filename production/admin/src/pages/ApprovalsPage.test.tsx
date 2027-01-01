import {describe,expect,it,vi} from 'vitest';
import {renderToStaticMarkup} from 'react-dom/server';
import {MemoryRouter} from 'react-router';
import {QueryClient,QueryClientProvider} from '@tanstack/react-query';
import {ApprovalsPage} from './ApprovalsPage';
import type {paths} from '../api/schema';
type QueuePage=paths['/api/v1/staff/approval-queue']['get']['responses'][200]['content']['application/json'];
type ApprovalRequest=QueuePage['items'][number];
vi.mock('../auth/auth',()=>({useMe:()=>({id:'staff',permissions:['application.review']})}));
const item:ApprovalRequest={id:'request-1',subject_type:'identity_kyc',status:'pending',current_step_id:'step',assigned_to:null,version:1,requested_at:'2026-12-11T00:00:00Z',step_name:'Identity verification',applicant_name:'Synthetic applicant'};
function render(items:ApprovalRequest[]){
 const client=new QueryClient({defaultOptions:{queries:{retry:false,staleTime:Infinity}}});
 client.setQueryData(['approvals','page','staff','','all',null],{items,hasMore:false,nextCursor:null} satisfies QueuePage);
 return renderToStaticMarkup(<MemoryRouter><QueryClientProvider client={client}><ApprovalsPage/></QueryClientProvider></MemoryRouter>);
}
describe('approval queue',()=>{
 it('renders an empty queue',()=>expect(render([])).toContain('No requests match these filters on this page.'));
 it('renders applicant and step from the server queue projection',()=>{
  const html=render([item]);expect(html).toContain('Synthetic applicant');expect(html).toContain('Identity verification');
 });
 it('offers assignment but not opening an unassigned request',()=>{
  const html=render([item]);expect(html).toContain('Assign to me');expect(html).not.toContain('Open review');
 });
 it('allows the current reviewer to open a request',()=>{
  const html=render([{...item,assigned_to:'staff'}]);expect(html).toContain('Open review');expect(html).toContain('/kyc/request-1');
 });
 it('opens an identity renewal on its own route',()=>{
  expect(render([{...item,subject_type:'kyc_renewal',assigned_to:'staff'}])).toContain('/kyc-renewals/request-1');
 });
 it('limits the Brokers queue to broker work and keeps its cache apart',()=>{
  const client=new QueryClient({defaultOptions:{queries:{retry:false,staleTime:Infinity}}});
  client.setQueryData(['approvals','page','staff','','all',null,'broker'],{items:[item],hasMore:false,nextCursor:null} satisfies QueuePage);
  const html=renderToStaticMarkup(<MemoryRouter><QueryClientProvider client={client}><ApprovalsPage scope="broker"/></QueryClientProvider></MemoryRouter>);
  expect(html).toContain('Pending broker approvals');expect(html).toContain('Synthetic applicant');
  expect(html).toContain('value="kyc_renewal"');
  for(const type of ['investor_registration','treasury_funding'])expect(html).not.toContain(`value="${type}"`);
 });
 it('does not offer opening another reviewer’s request',()=>{
  expect(render([{...item,assigned_to:'other'}])).not.toContain('Open review');
 });
});
